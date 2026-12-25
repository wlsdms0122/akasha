//
//  SourceQuestionReader.swift
//  Akasha
//

/// Reads the `source` open questions of a branch: what an entity tells or acts on knowing in an event that holds there,
/// where no one source of its knowing it gives, in every history, a knowing that goes on to the telling or acting. A
/// telling of an event selector is of each event it picks in some history.
struct SourceQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    private let reader = KnowingWayReader()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
    }
    
    // MARK: - Public
    func questions(in branch: String?) -> [OpenQuestionEntry] {
        let events = world.canon.records.filter { $0.event?.holds(in: branch) == true }
        var groups: [(entity: String, knowledge: Knowledge, written: JSONValue?, by: Set<String>)] = []
        for way in events.flatMap({ reader.ways(of: $0) }) where way.name == .tells || way.name == .uses {
            for knowledge in known(by: way, among: events) where needsSource(way, knowing: knowledge, in: branch) {
                if let index = groups.firstIndex(where: { $0.entity == way.entity && $0.knowledge == knowledge }) {
                    groups[index].by.insert(way.event)
                } else {
                    groups.append((entity: way.entity, knowledge: knowledge, written: way.written, by: [way.event]))
                }
            }
        }
        
        return groups.map { group in
            let by = group.by.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            let topic: JSONMember
            let key: String
            var proposition: Proposition?
            var events = by
            switch group.knowledge {
            case let .event(event):
                topic = JSONMember(name: "event", value: .string(event))
                key = event
                events.append(event)
                
            case let .proposition(known):
                proposition = known
                let written = group.written ?? .null
                topic = JSONMember(name: "that", value: written)
                key = writer.write(written)
            }
            let json = JSONValue.object(JSONObject(distinct: [
                JSONMember(name: "kind", value: .string(OpenQuestionKind.source.rawValue)),
                JSONMember(name: "entity", value: .string(group.entity)),
                topic,
                JSONMember(name: "by", value: .array(by.map { .string($0) }))
            ]))
            
            return OpenQuestionEntry(
                kind: .source,
                key: [group.entity, key],
                proposition: proposition,
                json: json,
                events: events
            )
        }
    }
    
    // MARK: - Private
    /// What the way is of: its event or proposition, or, for a selector, each event it may pick.
    private func known(by way: KnowingWay, among events: [CanonRecord]) -> [Knowledge] {
        switch way.learning {
        case let .event(event):
            return [.event(event)]
            
        case let .proposition(proposition):
            return [.proposition(proposition)]
            
        case .selected:
            return events.map { .event($0.id) }
        }
    }
    
    private func needsSource(_ way: KnowingWay, knowing knowledge: Knowledge, in branch: String?) -> Bool {
        var selector: EventSelector?
        if case let .selected(selected) = way.learning {
            selector = selected
        }
        
        return world.supervaluation.needsSource(
            knowledge,
            by: way.entity,
            stage: way.stage,
            at: way.event,
            field: way.field,
            selector: selector,
            in: branch
        )
    }
}
