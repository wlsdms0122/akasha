//
//  OpenQuestionReader.swift
//  Akasha
//

/// Gathers the open questions of a world in a branch, over the records that hold there and the histories of that
/// branch, in the order of the kinds and then by key. An `"undecided"` claim is listed as an open one is. Both the
/// `open` question and an impact's `open` read them here.
struct OpenQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    /// The records whose `question`, `time` and `claim` questions are read; every record where `nil`. The `source` and
    /// `route` questions are read over every record, as each weighs ways or stays of more than one.
    private let records: Set<String>?
    
    // MARK: - Initializer
    init(world: WorldHistory, records: Set<String>? = nil) {
        self.world = world
        self.records = records
    }
    
    // MARK: - Public
    /// `nil` is the one branch of a world without branches; `kinds` the kinds gathered, each read only where given.
    func questions(
        in branch: String?,
        of kinds: [OpenQuestionKind] = OpenQuestionKind.allCases
    ) -> [OpenQuestionEntry] {
        let entries = kinds.flatMap { questions(of: $0, in: branch) }
        
        return entries.sorted { $0.precedes($1) }
    }
    
    // MARK: - Private
    private func questions(of kind: OpenQuestionKind, in branch: String?) -> [OpenQuestionEntry] {
        switch kind {
        case .question:
            return questionRecords(in: branch)
            
        case .time:
            return times(in: branch)
            
        case .source:
            return SourceQuestionReader(world: world).questions(in: branch)
            
        case .route:
            return RouteQuestionReader(world: world).questions(in: branch)
            
        case .claim:
            return claims(in: branch)
        }
    }
    
    private func questionRecords(in branch: String?) -> [OpenQuestionEntry] {
        world.canon.records.compactMap { record in
            guard case .question = record.form, record.holds(in: branch), isRead(record) else { return nil }
            
            return entry(.question, JSONMember(name: "id", value: .string(record.id)))
        }
    }
    
    private func times(in branch: String?) -> [OpenQuestionEntry] {
        world.canon.records.compactMap { record in
            guard let event = record.event, event.holds(in: branch), isRead(record) else { return nil }
            
            let range = world.history.timeRange(of: .event(record.id, .start))
            guard range.earliest == nil || range.latest == nil else { return nil }
            
            return entry(.time, JSONMember(name: "event", value: .string(record.id)), events: [record.id])
        }
    }
    
    /// The `says` effects and the `believes` effects without `ends` of the events that hold in the branch whose truth
    /// is `"open"` there.
    private func claims(in branch: String?) -> [OpenQuestionEntry] {
        var entries: [OpenQuestionEntry] = []
        for record in world.canon.records where isRead(record) {
            guard let event = record.event, event.holds(in: branch) else { continue }
            
            for (index, effect) in (event.effects ?? []).enumerated() {
                let proposition: Proposition
                switch effect {
                case let .says(_, _, _, claim):
                    proposition = claim
                    
                case let .believes(_, _, claim, ends, _) where !ends:
                    proposition = claim
                    
                default:
                    continue
                }
                let truth = world.supervaluation.truth(of: proposition, in: branch)
                guard truth == .open || truth == .undecided else { continue }
                
                entries.append(entry(.claim, JSONMember(name: "claim", value: .string("\(record.id)/\(index)"))))
            }
        }
        
        return entries
    }
    
    private func isRead(_ record: CanonRecord) -> Bool {
        records?.contains(record.id) != false
    }
    
    /// The entry of a kind whose key is its one field beside `kind`.
    private func entry(_ kind: OpenQuestionKind, _ member: JSONMember, events: [String] = []) -> OpenQuestionEntry {
        let key: String
        if case let .string(text) = member.value {
            key = text
        } else {
            key = ""
        }
        let json = JSONValue.object(JSONObject(distinct: [
            JSONMember(name: "kind", value: .string(kind.rawValue)),
            member
        ]))
        
        return OpenQuestionEntry(kind: kind, key: [key], json: json, events: events)
    }
}
