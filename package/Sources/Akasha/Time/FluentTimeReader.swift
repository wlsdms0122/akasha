//
//  FluentTimeReader.swift
//  Akasha
//

// Reads a `fluent` proposition (AKASHA-5, Fluents) in the event calculus: its starts and stops are at the ends of
// their events, each read in a stage its effect's reference may mean, and the fluent at a point is read in the
// entity's personal order over the line of the point's reading (AKASHA-9, Personal time across branches): a change
// counts in the reading of its stage in a branch its event holds in, where that reading is on the line. In one choice
// of stage for the point and each change, with p the point's personal time and q each change's:
//
// - it holds where some start lies at or before p and no stop lies from that start to p;
// - it fails where some stop lies at or before p and no start lies after that stop and at or before p;
// - with no change at or before p, it has the value the history gives it before its first change (`ChoiceTable`).
//
// A stage `stage` names that does not hold the point has no personal time there, and the fluent read through it is
// `false` there (AKASHA-8, Personal time). Failing at every instant of a time `at` is read over a window whose
// instants are one interval, as each stretch from a start to the next stop missing it (`StageWindow`).
//
// The constraint is one alternative for each choice of stages, as a reference's stage is a choice each constraint
// reads on its own. It is not read where it would have more than `TimeConstraint`'s limit of alternatives, where the
// entity has a lived stretch, whose personal time is not tracked, or where the line, or whether a change counts on
// it, is not known (`StageTimeReader.readings(of:stage:at:event:on:)`).
struct FluentTimeReader {
    // MARK: - Property
    private let events: [(id: String, event: Event)]
    private let entities: [String: Entity]
    private let stageReader: StageTimeReader
    private let map: StageMap
    private let choices: ChoiceTable
    private let table: PointTable
    
    // MARK: - Initializer
    init(canon: Canon, stageReader: StageTimeReader, map: StageMap, choices: ChoiceTable, table: PointTable) {
        var events: [(id: String, event: Event)] = []
        var entities: [String: Entity] = [:]
        for record in canon.records {
            if let event = record.event {
                events.append((id: record.id, event: event))
            }
            if let entity = record.entity {
                entities[record.id] = entity
            }
        }
        
        self.events = events
        self.entities = entities
        self.stageReader = stageReader
        self.map = map
        self.choices = choices
        self.table = table
    }
    
    // MARK: - Public
    // The constraint the proposition makes, or its negation; none where it is not read.
    func constraints(of fluent: Fluent, stage: String?, at moment: Moment, isNegated: Bool) -> [TimeConstraint] {
        if isNegated, case .time = moment {
            return stageReader.window(of: moment).map { failing(fluent, stage: stage, over: $0) } ?? []
        }
        guard
            map.tracksPersonalTime(of: fluent.entity),
            let point = stageReader.point(of: moment, isNegated: isNegated),
            let initial = choices.initial(fluent, isNegated: isNegated) ?? (isNegated ? .always : nil)
        else {
            return []
        }
        
        let lines = stageReader.lines(of: fluent.entity, stage: stage, at: point.node, event: nil)
        guard !lines.isEmpty else { return [] }
        
        var result = TimeConstraint.never
        for (reading, line) in lines {
            guard let line, let changes = changes(of: fluent, on: line) else { return [] }
            
            var choicesOfStage: [[PersonalPoint?]] = [[]]
            for candidates in changes.map(\.readings) {
                choicesOfStage = choicesOfStage.flatMap { prefix in candidates.map { prefix + [$0] } }
                guard choicesOfStage.count <= 64 else { return [] }
            }
            for choice in choicesOfStage {
                guard
                    let value = value(
                        at: reading,
                        changes: zip(changes, choice).map { (isStart: $0.isStart, reading: $1) },
                        initial: initial,
                        isNegated: isNegated
                    ),
                    let joined = result.or(value)
                else {
                    return []
                }
                
                result = joined
            }
        }
        if let stage {
            let holding = TimeConstraint(map.holding(
                StageKey(entity: fluent.entity, start: stage),
                from: point.node,
                to: point.node
            ))
            let held = holding.and(result)
            guard let read = isNegated ? held.flatMap({ holding.negation()?.or($0) }) : held else { return [] }
            
            result = read
        }
        
        return TimeConstraint(point.atoms).and(result).map { [$0] } ?? []
    }
    
    // MARK: - Private
    // Where the fluent fails at every instant of a window whose instants are one interval (AKASHA-8, Time in
    // propositions), in each stage the reference may mean there: before its first change it does not hold, or a
    // change is given at or before the window, and each start lies after the window, or a stop at or after it is
    // given at or before the window; or another stage holds the instants. A start or stop with more than one reading
    // may have any of them, each a choice the constraint reads on its own.
    private func failing(_ fluent: Fluent, stage: String?, over window: StageWindow) -> [TimeConstraint] {
        guard map.tracksPersonalTime(of: fluent.entity) else { return [] }
        
        let initial = choices.initial(fluent, isNegated: true) ?? .always
        var constraints = [TimeConstraint(window.definitions)]
        for reading in stageReader.readings(of: fluent.entity, stage: stage, in: window) {
            guard let line = map.line(of: reading.key), let changes = changes(of: fluent, on: line) else { continue }
            
            func ends(_ changes: [FluentChange]) -> [(reading: PersonalPoint?, given: TimeConstraint)] {
                changes.flatMap { change in change.readings.map { (reading: $0, given: TimeConstraint.always) } }
            }
            let stops = ends(changes.filter { !$0.isStart })
            var stretches = [
                reading.window.misses(from: [nil], absent: initial, ends: ends(changes), isEndedEarlier: true)
            ]
            for start in changes where start.isStart {
                stretches.append(reading.window.misses(
                    from: start.readings,
                    absent: .never,
                    ends: stops,
                    isEndedEarlier: false
                ))
            }
            for stretch in stretches {
                if let failed = stretch?.or(reading.others) {
                    constraints.append(failed)
                }
            }
        }
        
        return constraints
    }
    
    // Where the fluent holds at `point` under one choice of stages, or, negated, where it fails.
    private func value(
        at point: PersonalPoint,
        changes: [(isStart: Bool, reading: PersonalPoint?)],
        initial: TimeConstraint,
        isNegated: Bool
    ) -> TimeConstraint? {
        let starts = changes.filter(\.isStart).map(\.reading)
        let stops = changes.filter { !$0.isStart }.map(\.reading)
        // Holding, a start and no stop from it to the point; failing, a stop and no start after it to the point.
        let (lasts, breaks) = isNegated ? (stops, starts) : (starts, stops)
        var result = TimeConstraint.never
        for last in lasts {
            var unbroken = compare(last, point, isStrict: false)
            for other in breaks {
                let before = compare(other, last, isStrict: !isNegated)
                guard
                    let outside = before.or(compare(point, other, isStrict: true)),
                    let narrowed = unbroken.and(outside)
                else {
                    return nil
                }
                
                unbroken = narrowed
            }
            guard let joined = result.or(unbroken) else { return nil }
            
            result = joined
        }
        var unchanged = initial
        for change in changes {
            guard let narrowed = unchanged.and(compare(point, change.reading, isStrict: true)) else { return nil }
            
            unchanged = narrowed
        }
        
        return result.or(unchanged)
    }
    
    // Where `first`'s personal time is at most `second`'s, or less where `isStrict`; `nil` is before every point.
    private func compare(_ first: PersonalPoint?, _ second: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let first else { return second == nil && isStrict ? .never : .always }
        guard let second else { return .never }
        
        return TimeConstraint([first.atMost(second, isStrict: isStrict)])
    }
    
    // Its changes on the line: each effect that starts or stops it in a reading of the line, and the entity's
    // `attributes` or `relations`; `nil` where whether one counts on the line is not known.
    private func changes(of fluent: Fluent, on line: [String?: Set<StageKey>]) -> [FluentChange]? {
        var changes: [FluentChange] = []
        for (id, event) in events {
            for effect in event.effects ?? [] {
                let isStart: Bool
                let stage: String?
                switch (effect, fluent) {
                case let (.attribute(entity, named, key, value), .attribute(subject, subjectKey, subjectValue)):
                    guard entity == subject, key == subjectKey else { continue }
                    
                    isStart = value == subjectValue
                    stage = named
                    
                case let (.relation(entity, named, relation, counterpart, ends), .relation(subject, kind, other)):
                    guard entity == subject, relation == kind, counterpart == other else { continue }
                    
                    isStart = !ends
                    stage = named
                    
                default:
                    continue
                }
                guard
                    let readings = stageReader.readings(
                        of: fluent.entity,
                        stage: stage,
                        at: table.node(.event(id, .end)),
                        event: id,
                        on: line
                    )
                else {
                    return nil
                }
                
                if !readings.isEmpty {
                    changes.append(FluentChange(isStart: isStart, readings: readings))
                }
            }
        }
        let entity = entities[fluent.entity]
        switch fluent {
        case let .attribute(_, key, value):
            if let given = entity?.attributes?[key] {
                changes.append(FluentChange(isStart: given == value, readings: [nil]))
            }
            
        case let .relation(_, relation, counterpart):
            let given = entity?.relations ?? []
            if given.contains(where: { $0.relation == relation && $0.counterpart == counterpart }) {
                changes.append(FluentChange(isStart: true, readings: [nil]))
            }
        }
        
        return changes
    }
}
