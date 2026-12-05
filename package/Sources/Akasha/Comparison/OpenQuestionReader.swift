//
//  OpenQuestionReader.swift
//  Akasha
//

/// Gathers the open questions of a world in a branch (AKASHA-6, Open questions; AKASHA-4, Open questions; AKASHA-11,
/// Open questions; AKASHA-2, Claims), over the records that hold there and the histories of that branch, in the order
/// of the kinds and then by key. An `"undecided"` claim is listed as an open one is (AKASHA-6, Answers). Both the
/// `open` question and an impact's `open` read them here.
struct OpenQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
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
        case .undecided:
            return undecided(in: branch)
            
        case .time:
            return times(in: branch)
            
        case .source:
            return SourceQuestionReader(world: world).questions(in: branch)
            
        case .way:
            return WayQuestionReader(world: world).questions(in: branch)
            
        case .claim:
            return claims(in: branch)
        }
    }
    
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
