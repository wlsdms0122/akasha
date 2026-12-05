//
//  StagesQuestion.swift
//  Akasha
//

/// `stages` (AKASHA-6, Questions): each stage of the entity in the branch (AKASHA-8, Stages and personal time;
/// AKASHA-9, Stages across branches), with the event of its start, the events its start's `from` names in ascending
/// code point order, the events of the stops that may belong to it, and the events of the lived stretches that may be
/// its, ordered by `start`, `null` first. In a world with branches, each also has the branch each stop of its `from` is
/// read in, in the same order.
///
/// A stop may belong to a stage that may mean it and may hold its event, and a lived stretch to one its entry may mean
/// and that may hold its presence, as far as the bounds between their points tell.
struct StagesQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"entity": <id>}"#
    static let answer = "each stage of the entity, with its start, its stops and its lived stretches"
    
    private let world: WorldHistory
    private let entity: String
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let entity = input.reader.id(input.required("entity"), of: .entity) else { return nil }
        
        self.world = input.world
        self.entity = entity
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            let history = world.history.reading(in: branch)
            let keys = history.map.stages(meant: entity, stage: nil, at: nil).sorted { first, second in
                guard let start = first.start else { return second.start != nil }
                guard let other = second.start else { return false }
                
                return start.utf8.lexicographicallyPrecedes(other.utf8)
            }
            let stages = keys.map { key in JSONValue.object(JSONObject(distinct: members(of: key, in: history))) }
            
            return [JSONMember(name: "stages", value: .array(stages))]
        }
    }
    
    // MARK: - Private
    private func members(of key: StageKey, in history: History) -> [JSONMember] {
        let from = history.map.stops(continuedBy: key).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        var stops: [String] = []
        var lived: [String] = []
        for record in world.canon.records {
            guard let event = record.event, event.holds(in: history.map.branch) else { continue }
            
            let id = record.id
            let start = history.node(of: .event(id, .start))
            let end = history.node(of: .event(id, .end))
            let isStop = event.stageChanges(of: entity).contains { !$0.isStart }
            if isStop, history.map.stopStages(of: entity, at: id).contains(key), let start, let end,
                history.mayHold(key, from: start, to: end) {
                stops.append(id)
            }
            for (index, participant) in (event.participants ?? []).enumerated() {
                guard participant.entity == entity, participant.lived != nil else { continue }
                let meant = history.map.stages(meant: entity, stage: participant.stage, at: id)
                guard meant.contains(key) else { continue }
                
                let from = participant.from == nil ? start : history.node(of: .entry(id, index: index, .start))
                let to = participant.to == nil ? end : history.node(of: .entry(id, index: index, .end))
                if let from, let to, history.mayHold(key, from: from, to: to), !lived.contains(id) {
                    lived.append(id)
                }
            }
        }
        var members = [
            JSONMember(name: "start", value: JSONValue(key.start)),
            JSONMember(name: "from", value: .array(from.map { .string($0) })),
            JSONMember(name: "stops", value: .array(stops.map { .string($0) })),
            JSONMember(name: "lived", value: .array(lived.map { .string($0) }))
        ]
        if !world.canon.branches.isEmpty {
            // `null` where the branch is not known, which the reference stage refuses.
            let branches = from.map { stop in
                JSONValue(history.map.readBranch(ofStop: stop, from: history.map.branch).first ?? nil)
            }
            members.append(JSONMember(name: "from_branches", value: .array(branches)))
        }
        
        return members
    }
}
