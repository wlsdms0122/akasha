//
//  FluentReader.swift
//  Akasha
//

/// Reads an impact's `fluent`, the topics of each participant given by `FluentTopicReader`. A truth is `nil` on a side
/// whose world does not hold the event in the branch, and each proposition is read once in each world and branch,
/// however many participants and branches of the comparison read it.
struct FluentReader {
    // MARK: - Property
    private let before: WorldHistory
    private let after: WorldHistory
    /// The records whose items are read; every record where `nil`.
    private let records: Set<String>?
    /// Whether the records read hold an entity of either world.
    private let isReadingEntity: Bool
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory, records: Set<String>? = nil) {
        self.before = before
        self.after = after
        self.records = records
        self.isReadingEntity = [before, after].contains { world in
            records?.contains { world.canon.record($0)?.entity != nil } ?? true
        }
    }
    
    // MARK: - Public
    /// By event, then by `holds` in the compact form, then by branch; `branch` is written in each where it is not
    /// `nil`.
    func changes(in branches: [String?]) -> [FluentEntry] {
        let worlds = [before, after]
        let readers = [
            FluentTopicReader(world: before, other: after.canon),
            FluentTopicReader(world: after, other: before.canon)
        ]
        let events = before.events.filter { after.canon.record($0)?.event != nil }
        // By world, before at 0, and by its own branch read.
        var topics: [[String?: [String: [FluentTopic]]]] = [[:], [:]]
        var truths: [[String?: [String: Truth]]] = [[:], [:]]
        var changes: [FluentEntry] = []
        for branch in branches {
            let ownBranches: [String??] = worlds.map { $0.isRead(in: branch) ? .some($0.ownBranch(branch)) : nil }
            for (index, ownBranch) in ownBranches.enumerated() {
                guard let ownBranch, topics[index][ownBranch] == nil else { continue }
                
                topics[index][ownBranch] = readers[index].topics(in: ownBranch)
            }
            for event in events {
                // The own branch of each world that holds the event in the branch.
                let reading: [String??] = worlds.indices.map { index in
                    guard
                        let ownBranch = ownBranches[index],
                        worlds[index].canon.record(event)?.event?.holds(in: ownBranch) == true
                    else {
                        return nil
                    }
                    
                    return .some(ownBranch)
                }
                guard reading.contains(where: { $0 != nil }) else { continue }
                
                for entity in participants(of: event) {
                    var read: [FluentTopic] = []
                    let held = worlds.indices.flatMap { index in
                        ownBranches[index].flatMap { topics[index][$0]?[entity] } ?? []
                    }
                    for topic in held where isRead(topic, at: event) && !read.contains(topic) {
                        read.append(topic)
                        let holds = topic.json(of: entity, at: event)
                        let key = writer.write(holds)
                        let proposition = topic.proposition(of: entity, at: event)
                        var sides: [Truth?] = []
                        for (index, ownBranch) in reading.enumerated() {
                            guard let ownBranch else {
                                sides.append(nil)
                                continue
                            }
                            
                            let truth = truths[index][ownBranch]?[key]
                                ?? worlds[index].supervaluation.truth(of: proposition, in: ownBranch)
                            truths[index][ownBranch, default: [:]][key] = truth
                            sides.append(truth)
                        }
                        guard sides[0] != sides[1] else { continue }
                        
                        let change = FluentEntry(
                            event: event,
                            holds: holds,
                            key: key,
                            old: sides[0]?.rawValue,
                            new: sides[1]?.rawValue,
                            branch: branch
                        )
                        changes.append(change)
                    }
                }
            }
        }
        
        return changes.sorted { $0.precedes($1) }
    }
    
    // MARK: - Private
    /// Whether the topic is read at the event: the event is of the records read, or the topic is an event of them, as a
    /// `public` event is a topic of every entity without being named, or it is knowing a proposition that ranges over
    /// every entity, whose truth the records of any of them may change, while they hold one.
    private func isRead(_ topic: FluentTopic, at event: String) -> Bool {
        guard let records, !records.contains(event) else { return true }
        
        switch topic {
        case let .event(known):
            return records.contains(known)
            
        case let .knowing(proposition, _):
            return isReadingEntity && RecordParts.rangesOverEntities(proposition)
            
        case .fluent, .believing:
            return false
        }
    }
    
    /// The entities of the event's participants after, each once, that both worlds hold as entities.
    private func participants(of event: String) -> [String] {
        var entities: [String] = []
        for participant in after.canon.record(event)?.event?.participants ?? [] {
            let entity = participant.entity
            let isHeld = [before, after].allSatisfy { $0.canon.record(entity)?.entity != nil }
            if isHeld, !entities.contains(entity) {
                entities.append(entity)
            }
        }
        
        return entities
    }
}
