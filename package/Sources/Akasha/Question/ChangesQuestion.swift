//
//  ChangesQuestion.swift
//  Akasha
//

/// `changes` (AKASHA-6, Questions, Changes): each effect of an event of the branch that starts a fluent the pattern
/// matches, and each `relation` effect with `ends` that stops one, with the range of the event's end, and the ages and
/// the time lived there of the fluent's entity, its `a` for a relation, in the stage the effect's reference means,
/// ordered by event and then by the fluent's compact JSON text.
///
/// The ages and the time lived are joined over the stages the reference may mean that may hold the event's end, each
/// taken over every history; `null` where none may. The time lived is `null` where a stage's line reaches a first stage
/// whose start is not recorded, and unbounded where the entity has a lived stretch, whose personal time is not tracked.
struct ChangesQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"fluent": <fluent pattern>}"#
    static let answer = "every effect that starts or stops a fluent the pattern matches, with its range"
    
    private let world: WorldHistory
    private let pattern: FluentPattern
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let pattern = FluentPattern(input.required("fluent"), reader: input.reader) else { return nil }
        
        self.world = input.world
        self.pattern = pattern
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            let history = world.history.reading(in: branch)
            var entries: [(event: String, fluent: String, value: JSONValue)] = []
            for record in world.canon.records {
                guard let event = record.event, event.holds(in: branch) else { continue }
                
                for effect in event.effects ?? [] {
                    guard let change = change(of: effect), pattern.matches(change.fluent) else { continue }
                    
                    let fluent = json(of: change.fluent)
                    let text = writer.write(fluent)
                    guard !entries.contains(where: { $0.event == record.id && $0.fluent == text }) else { continue }
                    
                    let value = entry(
                        at: record.id,
                        fluent: fluent,
                        isStart: change.isStart,
                        stage: change.stage,
                        of: change.fluent.entity,
                        in: history
                    )
                    entries.append((event: record.id, fluent: text, value: value))
                }
            }
            let sorted = entries.sorted { first, second in
                guard first.event == second.event else {
                    return first.event.utf8.lexicographicallyPrecedes(second.event.utf8)
                }
                
                return first.fluent.utf8.lexicographicallyPrecedes(second.fluent.utf8)
            }
            
            return [JSONMember(name: "changes", value: .array(sorted.map(\.value)))]
        }
    }
    
    // MARK: - Private
    /// The fluent an `attribute` or `relation` effect names, whether it starts it, and the stage its reference names.
    private func change(of effect: Effect) -> (fluent: Fluent, isStart: Bool, stage: String?)? {
        switch effect {
        case let .attribute(entity, stage, key, value):
            return (fluent: .attribute(entity: entity, key: key, value: value), isStart: true, stage: stage)
            
        case let .relation(entity, stage, relation, counterpart, ends):
            let fluent = Fluent.relation(entity: entity, relation: relation, counterpart: counterpart)
            
            return (fluent: fluent, isStart: !ends, stage: stage)
            
        default:
            return nil
        }
    }
    
    private func json(of fluent: Fluent) -> JSONValue {
        let name: String
        let members: [JSONMember]
        switch fluent {
        case let .attribute(entity, key, value):
            name = "attribute"
            members = [
                JSONMember(name: "entity", value: .string(entity)),
                JSONMember(name: "key", value: .string(key)),
                JSONMember(name: "value", value: value)
            ]
            
        case let .relation(entity, relation, counterpart):
            name = "relation"
            members = [
                JSONMember(name: "a", value: .string(entity)),
                JSONMember(name: "relation", value: .string(relation)),
                JSONMember(name: "b", value: .string(counterpart))
            ]
        }
        
        return .object(JSONObject(distinct: [JSONMember(name: name, value: .object(JSONObject(distinct: members)))]))
    }
    
    private func entry(
        at event: String,
        fluent: JSONValue,
        isStart: Bool,
        stage: String?,
        of entity: String,
        in history: History
    ) -> JSONValue {
        let point = TimePoint.event(event, .end)
        let stages = history.node(of: point).map { node in
            history.map.stages(meant: entity, stage: stage, at: event).filter { key in
                history.mayHold(key, from: node, to: node)
            }
        } ?? []
        let ages = stages.compactMap { history.ages(of: $0, at: point) }
        let joined = ages.first.map { first in ages.dropFirst().reduce(first) { $0.joined(with: $1) } }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "event", value: .string(event)),
            JSONMember(name: "fluent", value: fluent),
            JSONMember(name: "change", value: .string(isStart ? "start" : "stop")),
            JSONMember(name: "range", value: history.timeRange(of: point).json),
            JSONMember(name: "ages", value: AgeRange.json(of: joined)),
            JSONMember(name: "lived", value: lived(of: entity, in: stages, at: point, history: history))
        ]))
    }
    
    /// The time lived at the point in any of the stages, as a length; `null` where there is none or a stage reaches
    /// back to a first stage whose start is not recorded.
    private func lived(of entity: String, in stages: [StageKey], at point: TimePoint, history: History) -> JSONValue {
        guard !stages.isEmpty, stages.allSatisfy({ hasRecordedStart($0, in: history.map, visited: []) }) else {
            return .null
        }
        guard history.map.tracksPersonalTime(of: entity) else {
            return .object(JSONObject(distinct: DistanceRange(least: nil, most: nil).members))
        }
        
        let times = stages.compactMap { history.personalTime(of: $0, at: point) }
        guard let first = times.first, times.count == stages.count else { return .null }
        
        let joined = times.dropFirst().reduce(first) { $0.joined(with: $1) }
        
        return .object(JSONObject(distinct: joined.members))
    }
    
    /// Whether every first stage the stage's start reaches through the stops it is `from` has a recorded start.
    private func hasRecordedStart(_ key: StageKey, in map: StageMap, visited: Set<StageKey>) -> Bool {
        guard key.start != nil, !visited.contains(key) else { return false }
        
        return map.stops(continuedBy: key).allSatisfy { stop in
            let earlier = map.stopStages(of: key.entity, at: stop)
            
            return !earlier.isEmpty && earlier.allSatisfy {
                hasRecordedStart($0, in: map, visited: visited.union([key]))
            }
        }
    }
}
