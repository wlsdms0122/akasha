//
//  OpenQuestionReader.swift
//  Akasha
//

/// Gathers the open questions of a world in a branch (AKASHA-6, Open questions), over the records that hold there and
/// the histories of that branch, in the order of the kinds and then by key: each `open` record; each event whose start
/// is unbounded on either side; the `source` and `way` questions (AKASHA-4, Open questions); and each claim whose truth
/// is `"open"` (AKASHA-2, Claims), or `"undecided"`, listed as an open one is (AKASHA-6, Answers), named
/// `<event>/<index of the effect>`. Both the `open` question and an impact's `open` read them here.
struct OpenQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
    }
    
    // MARK: - Public
    /// `nil` is the one branch of a world without branches.
    func questions(in branch: String?) -> [OpenQuestionEntry] {
        let entries = undecided(in: branch)
            + times(in: branch)
            + SourceQuestionReader(world: world).questions(in: branch)
            + WayQuestionReader(world: world).questions(in: branch)
            + claims(in: branch)
        
        return entries.sorted { $0.precedes($1) }
    }
    
    // MARK: - Private
    private func undecided(in branch: String?) -> [OpenQuestionEntry] {
        world.canon.records.compactMap { record in
            guard case .open = record.form, record.holds(in: branch) else { return nil }
            
            return entry(.undecided, JSONMember(name: "id", value: .string(record.id)))
        }
    }
    
    private func times(in branch: String?) -> [OpenQuestionEntry] {
        world.canon.records.compactMap { record in
            guard let event = record.event, event.holds(in: branch) else { return nil }
            
            let range = world.history.timeRange(of: .event(record.id, .start))
            guard range.earliest == nil || range.latest == nil else { return nil }
            
            return entry(.time, JSONMember(name: "event", value: .string(record.id)))
        }
    }
    
    /// The `says` effects and the `believes` effects without `ends` of the events that hold in the branch whose truth
    /// is `"open"` there.
    private func claims(in branch: String?) -> [OpenQuestionEntry] {
        var entries: [OpenQuestionEntry] = []
        for record in world.canon.records {
            guard let event = record.event, event.holds(in: branch) else { continue }
            
            for (index, effect) in (event.effects ?? []).enumerated() {
                let proposition: Proposition
                switch effect {
                case let .says(_, _, _, claim):
                    proposition = claim
                    
                case let .believes(_, _, claim, ends) where !ends:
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
    
    /// The entry of a kind whose key is its one field beside `kind`.
    private func entry(_ kind: OpenQuestionKind, _ member: JSONMember) -> OpenQuestionEntry {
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
        
        return OpenQuestionEntry(kind: kind, key: [key], json: json)
    }
}
