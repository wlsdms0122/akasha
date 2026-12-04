//
//  FluentTimeReader.swift
//  Akasha
//

// Reads a `fluent` proposition (AKASHA-5, Fluents) in the event calculus: its starts and stops are at the ends of
// their events, each read in a stage its effect's reference may mean, and the fluent at a point is read in the
// entity's personal order. In one choice of stage for the point and each change, with p the point's personal time
// and q each change's:
//
// - it holds where some start lies at or before p and no stop lies from that start to p;
// - it fails where some stop lies at or before p and no start lies after that stop and at or before p;
// - with no change at or before p, it has the value the history gives it before its first change (`ChoiceTable`).
//
// A stage `stage` names that does not hold the point has no personal time there, and the fluent read through it is
// `false` there (AKASHA-8, Personal time).
//
// The constraint is one alternative for each choice of stages, as a reference's stage is a choice each constraint
// reads on its own. It is not read where it would have more than `TimeConstraint`'s limit of alternatives, where the
// entity has a lived stretch, whose personal time is not tracked, or where a change's event holds only in some
// branches.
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
        guard
            map.tracksPersonalTime(of: fluent.entity),
            let point = stageReader.point(of: moment, isNegated: isNegated),
            let changes = changes(of: fluent),
            let initial = choices.initial(fluent, isNegated: isNegated) ?? (isNegated ? .always : nil)
        else {
            return []
        }
        
        let readings = stageReader.readings(of: fluent.entity, stage: stage, at: point.node, event: nil)
        var choicesOfStage: [[PersonalPoint?]] = [[]]
        for candidates in [readings.map { Optional($0) }] + changes.map(\.readings) {
            guard !candidates.isEmpty else { return [] }
            
            choicesOfStage = choicesOfStage.flatMap { prefix in candidates.map { prefix + [$0] } }
            guard choicesOfStage.count <= 64 else { return [] }
        }
        
        var result = TimeConstraint.never
        for choice in choicesOfStage {
            guard
                let reading = choice.first ?? nil,
                let value = value(
                    at: reading,
                    changes: zip(changes, choice.dropFirst()).map { (isStart: $0.isStart, reading: $1) },
                    initial: initial,
                    isNegated: isNegated
                ),
                let joined = result.or(value)
            else {
                return []
            }
            
            result = joined
        }
        if let stage {
            let holding = TimeConstraint(map.holding(
                StageKey(entity: fluent.entity, start: stage),
                from: point.node,
                to: point.node
            ))
            let held = holding.and(result)
            guard let read = isNegated ? held.flatMap { holding.negation()?.or($0) } : held else { return [] }
            
            result = read
        }
        
        return TimeConstraint(point.atoms).and(result).map { [$0] } ?? []
    }
    
    // MARK: - Private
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
    
    // Its changes: each effect that starts or stops it, and the entity's `attributes` or `relations`; `nil` where an
    // event of one holds only in some branches.
    private func changes(of fluent: Fluent) -> [FluentChange]? {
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
                guard event.branches == nil else { return nil }
                
                let readings = stageReader.readings(
                    of: fluent.entity,
                    stage: stage,
                    at: table.node(.event(id, .end)),
                    event: id
                )
                changes.append(FluentChange(isStart: isStart, readings: readings))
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
