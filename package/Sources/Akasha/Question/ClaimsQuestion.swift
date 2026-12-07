//
//  ClaimsQuestion.swift
//  Akasha
//

/// The `claims` question. A stop of the claim's entity with an equal proposition gives it up in some history where it
/// may end no earlier than the claim's event and no other such stop surely ends between them, as far as the bounds
/// between their ends tell in world time.
struct ClaimsQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let list: String? = "claims"
    static let input = #"{"entity"?: <id>, "select"?: <select>}, select without type"#
    static let answer = #"{"claims": [{"claim": <name>, "entity": <id>, "truth": <truth>, "stops"?: [<id>], "#
        + #""lasts"?: <span>, "lapse"?: <lapse>}]}"#
    static let answerFields = [
        "claims: every claim, or each claim whose says or believes effect has the entity as entity, of those select "
            + "picks by their events",
        "  claim: the claim's name, <event id>/<n>, n the index of its says or believes effect in the event's effects",
        "  entity: the entity of that effect",
        "  truth: the claim's truth",
        "  stops: for a believes claim, the events whose believes effect with ends gives it up in some history",
        "  lasts: the effect's lasts, as written",
        "  lapse: the lapse of believing the claim"
    ]
    
    private let world: WorldHistory
    private let entity: String?
    private let selection: SelectionReader
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let field = input.field("entity")
        let entity = input.reader.id(field, of: .entity)
        let selectField = input.field("select")
        let selection = Selection(selectField, types: [], reader: input.reader)
        guard field == nil || entity != nil, selectField == nil || selection != nil else { return nil }
        
        self.world = input.world
        self.entity = entity
        self.selection = SelectionReader(selection, world: input.world)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            var claims: [(name: String, value: JSONValue)] = []
            for record in world.canon.records {
                guard let event = record.event, event.holds(in: branch) else { continue }
                
                var picked: Truth?
                for (index, effect) in (event.effects ?? []).enumerated() {
                    guard let held = held(by: effect) else { continue }
                    
                    let truth = picked ?? selection.truth(of: nil, resting: [record.id], in: branch)
                    picked = truth
                    guard truth != .false else { continue }
                    
                    let name = "\(record.id)/\(index)"
                    let claim = claim(name, held: held, of: effect, at: (record.id, index), in: branch, picked: truth)
                    claims.append((name: name, value: claim))
                }
            }
            let sorted = claims.sorted { $0.name.utf8.lexicographicallyPrecedes($1.name.utf8) }.map(\.value)
            
            return [JSONMember(name: "claims", value: .array(sorted))]
        }
    }
    
    // MARK: - Private
    /// The claim the effect holds, a `says` or a `believes` without `ends`, with its holder; `nil` where it holds none
    /// or the holder is not the entity asked of.
    private func held(by effect: Effect) -> (speaker: String, proposition: Proposition, isBelief: Bool)? {
        let held: (speaker: String, proposition: Proposition, isBelief: Bool)
        switch effect {
        case let .says(speaker, _, _, proposition):
            held = (speaker, proposition, false)
            
        case let .believes(believer, _, proposition, ends, _):
            guard !ends else { return nil }
            
            held = (believer, proposition, true)
            
        default:
            return nil
        }
        guard entity == nil || entity == held.speaker else { return nil }
        
        return held
    }
    
    /// The entry of the claim `held` by the effect.
    private func claim(
        _ name: String,
        held: (speaker: String, proposition: Proposition, isBelief: Bool),
        of effect: Effect,
        at place: (event: String, index: Int),
        in branch: String?,
        picked: Truth
    ) -> JSONValue {
        let (speaker, proposition, isBelief) = held
        let truth = world.supervaluation.truth(of: proposition, in: branch)
        var members = [
            JSONMember(name: "claim", value: .string(name)),
            JSONMember(name: "entity", value: .string(speaker)),
            JSONMember(name: "truth", value: .string(truth.rawValue))
        ]
        if isBelief {
            let stops = self.stops(of: proposition, by: speaker, from: place.event, in: branch).map {
                JSONValue.string($0)
            }
            members.append(JSONMember(name: "stops", value: .array(stops)))
            let lapses = LapseReader(world: world, branch: branch)
            members += lapses.members(of: effect, at: place.event, index: place.index)
        }
        
        return selection.entry(members, picked: picked)
    }
    
    /// The events of the branch with a `believes` effect of the entity with `ends` whose proposition is equal to the
    /// claim's that give it up in some history, in ascending code point order.
    private func stops(of claim: Proposition, by entity: String, from event: String, in branch: String?) -> [String] {
        let history = world.history
        let candidates = world.canon.records.compactMap { record -> String? in
            guard let stopping = record.event, stopping.holds(in: branch) else { return nil }
            
            let stops = (stopping.effects ?? []).contains { effect in
                guard case let .believes(believer, _, proposition, ends, _) = effect else { return false }
                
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
