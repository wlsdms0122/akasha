//
//  ChangesQuestion.swift
//  Akasha
//

/// The `changes` question. The ages and the time lived are joined over the stages the reference may mean, each over the
/// histories in which it means that stage and the stage holds the event's end, `null` where none does. The time lived
/// is `null` where any of them reaches back to a first stage whose start is not recorded.
struct ChangesQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let list: String? = "changes"
    static let input = #"{"fluent": <fluent pattern>, "select"?: <select>}, select without type"#
    static let answer = #"{"changes": [{"event": <id>, "fluent": <fluent>, "change": "start" | "stop", "#
        + #""range": <range>, "ages": <ages> | null, "lived": <length> | null, "lasts"?: <span>, "lapse"?: <lapse>}]}"#
    static let answerFields = [
        "changes: every effect that starts or stops a fluent the pattern matches, of those select picks by their "
            + "events, ordered by event and then fluent",
        "  event: the event whose effect it is",
        "  fluent: the fluent the effect names",
        #"  change: "start" where the effect starts the fluent, "stop" where a relation effect with ends stops it"#,
        "  range: the range of the event's end, where the change takes place",
        "  ages: the ages there of the fluent's entity, a relation's a, null where it has none there",
        "  lived: the time that entity has lived there in its stage, null where its stage has no recorded start or "
            + "it has no stage there",
        "  lasts: the effect's lasts, as written",
        "  lapse: the lapse of the fluent it starts"
    ]
    
    private let world: WorldHistory
    private let pattern: FluentPattern
    private let selection: SelectionReader
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let pattern = FluentPattern(input.required("fluent"), reader: input.reader)
        let selectField = input.field("select")
        let selection = Selection(selectField, types: [], reader: input.reader)
        guard let pattern, selectField == nil || selection != nil else { return nil }
        
        self.world = input.world
        self.pattern = pattern
        self.selection = SelectionReader(selection, world: input.world)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            let history = world.history.reading(in: branch)
            let lapses = LapseReader(world: world, branch: branch)
            var entries: [(event: String, fluent: String, value: JSONValue)] = []
            for record in world.canon.records {
                guard let event = record.event, event.holds(in: branch) else { continue }
                
                let matching = (event.effects ?? []).enumerated().compactMap { index, effect in
                    effect.change.flatMap { pattern.matches($0.fluent) ? (index, effect, $0) : nil }
                }
                guard !matching.isEmpty else { continue }
                
                let picked = selection.truth(of: nil, resting: [record.id], in: branch)
                guard picked != .false else { continue }
                
                for (index, effect, change) in matching {
                    let fluent = change.fluent.json
                    let text = writer.write(fluent)
                    guard !entries.contains(where: { $0.event == record.id && $0.fluent == text }) else { continue }
                    
                    let value = entry(
                        at: record.id,
                        fluent: fluent,
                        isStart: change.isStart,
                        reference: history.reference(
                            to: change.fluent.entity,
                            stage: effect.stage,
                            effect: index,
                            in: record.id
                        ),
                        in: history,
                        lapse: change.isStart ? lapses.members(of: effect, at: record.id, index: index) : [],
                        picked: picked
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
    private func entry(
        at event: String,
        fluent: JSONValue,
        isStart: Bool,
        reference: EventReference,
        in history: History,
        lapse: [JSONMember],
        picked: Truth
    ) -> JSONValue {
        let point = TimePoint.event(event, .end)
        let stages = history.meanings(of: reference, isHeld: false).compactMap { key, held in
            held.holding(key, at: reference.to).map { (key: key, held: $0) }
        }
        let ages = stages.compactMap { $0.held.ages(of: $0.key, at: point) }
        let joined = ages.first.map { first in ages.dropFirst().reduce(first) { $0.joined(with: $1) } }
        
        return selection.entry([
            JSONMember(name: "event", value: .string(event)),
            JSONMember(name: "fluent", value: fluent),
            JSONMember(name: "change", value: .string(isStart ? "start" : "stop")),
            JSONMember(name: "range", value: history.timeRange(of: point).json),
            JSONMember(name: "ages", value: AgeRange.json(of: joined)),
            JSONMember(name: "lived", value: lived(in: stages, at: point))
        ] + lapse, picked: picked)
    }
    
    /// The time lived at the point in any of the stages, as a length; `null` where there is none or a stage reaches
    /// back to a first stage whose start is not recorded.
    private func lived(in stages: [(key: StageKey, held: History)], at point: TimePoint) -> JSONValue {
        guard !stages.isEmpty, stages.allSatisfy({ hasRecordedStart($0.key, in: $0.held.map, visited: []) }) else {
            return .null
        }
        let times = stages.compactMap { $0.held.personalTime(of: $0.key, at: point) }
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
