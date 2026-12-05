//
//  ClaimsQuestion.swift
//  Akasha
//

/// `claims` (AKASHA-6, Questions; AKASHA-2, Claims): each claim of the events that hold in the branch, or, given an
/// entity, each whose `says` or `believes` effect has it as `entity`, with that entity and the claim's truth there,
/// and, for a `believes` claim, the events whose `believes` effect with `ends` gives it up in some history, ordered by
/// name.
///
/// A stop of the claim's entity with an equal proposition gives it up in some history where it may end no earlier than
/// the claim's event and no other such stop surely ends between them, as far as the bounds between their ends tell in
/// world time.
struct ClaimsQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"entity"?: <id>}"#
    static let answer = "every claim, or each claim about the entity, with its truth"
    
    private let world: WorldHistory
    private let entity: String?
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let field = input.field("entity")
        let entity = input.reader.id(field, of: .entity)
        guard field == nil || entity != nil else { return nil }
        
        self.world = input.world
        self.entity = entity
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            var claims: [(name: String, value: JSONValue)] = []
            for record in world.canon.records {
                guard let event = record.event, event.holds(in: branch) else { continue }
                
                for (index, effect) in (event.effects ?? []).enumerated() {
                    let name = "\(record.id)/\(index)"
                    guard let claim = claim(name, of: effect, at: record.id, in: branch) else { continue }
                    
                    claims.append((name: name, value: claim))
                }
            }
            let sorted = claims.sorted { $0.name.utf8.lexicographicallyPrecedes($1.name.utf8) }.map(\.value)
            
            return [JSONMember(name: "claims", value: .array(sorted))]
        }
    }
    
    // MARK: - Private
    /// The entry of the effect's claim, `nil` where it holds none or is not of the entity asked of.
    private func claim(_ name: String, of effect: Effect, at event: String, in branch: String?) -> JSONValue? {
        let speaker: String
        let proposition: Proposition
        var isBelief = false
        switch effect {
        case let .says(said, _, _, claim):
            speaker = said
            proposition = claim
            
        case let .believes(believer, _, claim, ends):
            guard !ends else { return nil }
            
            speaker = believer
            proposition = claim
            isBelief = true
            
        default:
            return nil
        }
        guard entity == nil || entity == speaker else { return nil }
        
        let truth = world.supervaluation.truth(of: proposition, in: branch)
        var members = [
            JSONMember(name: "claim", value: .string(name)),
            JSONMember(name: "entity", value: .string(speaker)),
            JSONMember(name: "truth", value: .string(truth.rawValue))
        ]
        if isBelief {
            let stops = self.stops(of: proposition, by: speaker, from: event, in: branch).map { JSONValue.string($0) }
            members.append(JSONMember(name: "stops", value: .array(stops)))
        }
        
        return .object(JSONObject(distinct: members))
    }
    
    /// The events of the branch with a `believes` effect of the entity with `ends` whose proposition is equal to the
    /// claim's that give it up in some history, in ascending code point order.
    private func stops(of claim: Proposition, by entity: String, from event: String, in branch: String?) -> [String] {
        let history = world.history
        let candidates = world.canon.records.compactMap { record -> String? in
            guard let stopping = record.event, stopping.holds(in: branch) else { return nil }
            
            let stops = (stopping.effects ?? []).contains { effect in
                guard case let .believes(believer, _, proposition, ends) = effect else { return false }
                
                return ends && believer == entity && proposition == claim
            }
            
            return stops ? record.id : nil
        }
        guard let start = history.node(of: .event(event, .end)) else { return [] }
        
        let ends = candidates.compactMap { id in history.node(of: .event(id, .end)).map { (id: id, node: $0) } }
        let reachable = ends.filter { history.mayFollow(fromNode: start, toNode: $0.node) }
        let first = reachable.filter { stop in
            !ends.contains { other in
                other.id != stop.id && isSurelyBetween(other.node, from: start, to: stop.node, in: history)
            }
        }
        
        return first.map(\.id).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    /// Whether the node lies no earlier than `start` and before `end` in every history.
    private func isSurelyBetween(_ node: Int, from start: Int, to end: Int, in history: History) -> Bool {
        guard
            let after = history.distance(fromNode: start, toNode: node)?.least,
            let before = history.distance(fromNode: node, toNode: end)?.least
        else {
            return false
        }
        
        return after.value >= 0 && (before.value > 0 || before.value == 0 && before.isStrict)
    }
}
