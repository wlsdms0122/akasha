//
//  FluentReader.swift
//  Akasha
//

/// Reads an impact's `fluent` (AKASHA-1, Acceptance): for every event that exists before and after a batch, and each
/// participant the event has after, every fluent, knowing and believing of the participant that either world gives a
/// topic of (`FluentTopicReader`), read at the event's start, whose truth differs before and after. Each is read in
/// each branch, in a world where the event holds there, and is `nil` on a side where it does not.
///
/// A proposition is read once in each world and branch, however many participants and branches of the comparison read
/// it; a world without branches reads its one branch for every branch of the other.
struct FluentReader {
    // MARK: - Property
    private let before: WorldHistory
    private let after: WorldHistory
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory) {
        self.before = before
        self.after = after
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
                
                var read: Set<String> = []
                for entity in participants(of: event) {
                    let held = worlds.indices.flatMap { index in
                        ownBranches[index].flatMap { topics[index][$0]?[entity] } ?? []
                    }
                    for topic in held {
                        let holds = topic.json(of: entity, at: event)
                        let key = writer.write(holds)
                        guard read.insert(key).inserted else { continue }
                        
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
