//
//  FluentTimeReader.swift
//  Akasha
//

/// Reads a `fluent` proposition (AKASHA-5, Fluents, Lapses; AKASHA-9, Personal time across branches) as one alternative
/// for each choice of stages for the point and each change; failing at every instant of a time `at` is read over a
/// `StageWindow`. It is not read past `WorkBudget.alternatives` choices or alternatives, where the entity has a
/// lived stretch, or where the line, or whether a change counts on it, is not known
/// (`StageTimeReader.readings(of:stage:at:event:on:)`).
struct FluentTimeReader {
    // MARK: - Property
    /// Each event with its `effects` as the record writes them.
    private let events: [(id: String, event: Event, effects: [JSONValue])]
    /// Each entity with its `relations` as the record writes them.
    private let entities: [String: (entity: Entity, relations: [JSONValue])]
    private let stageReader: StageTimeReader
    private let map: StageMap
    private let choices: ChoiceTable
    private let table: PointTable
    
    // MARK: - Initializer
    init(canon: Canon, stageReader: StageTimeReader, map: StageMap, choices: ChoiceTable, table: PointTable) {
        var events: [(id: String, event: Event, effects: [JSONValue])] = []
        var entities: [String: (entity: Entity, relations: [JSONValue])] = [:]
        for record in canon.records {
            if let event = record.event {
                events.append((id: record.id, event: event, effects: Self.entries(of: record, field: "effects")))
            }
            if let entity = record.entity {
                entities[record.id] = (entity: entity, relations: Self.entries(of: record, field: "relations"))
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
    /// The constraint the proposition makes, or its negation; `.unknown` where it is not read.
    func constraints(of fluent: Fluent, stage: String?, at moment: Moment, isNegated: Bool) -> [TimeConstraint] {
        if isNegated, case .time = moment {
            return stageReader.window(of: moment).map { failing(fluent, stage: stage, over: $0) } ?? [.unknown]
        }
        guard
            map.tracksPersonalTime(of: fluent.entity),
            let point = stageReader.point(of: moment, isNegated: isNegated)
        else {
            return [.unknown]
        }
        
        let initial = choices.initial(fluent, isNegated: isNegated)
        let lines = stageReader.lines(of: fluent.entity, stage: stage, at: point.node, event: nil)
        guard !lines.isEmpty || stage != nil else { return [.unknown] }
        
        var result = TimeConstraint.never
        for (reading, line) in lines {
            guard let line, let changes = changes(of: fluent, on: line) else { return [.unknown] }
            
            let budget = WorkBudget.current
            var choicesOfStage: [[PersonalPoint?]] = [[]]
            for candidates in changes.map(\.readings) {
                choicesOfStage = choicesOfStage.flatMap { prefix in candidates.map { prefix + [$0] } }
                guard budget.allows(choicesOfStage.count, upTo: budget.alternatives) else { return [.unknown] }
            }
            for choice in choicesOfStage {
                let value = value(
                    at: reading,
                    changes: zip(changes, choice).map { change, reading in
                        (isStart: change.isStart, reading: reading, lapse: change.lapse(at: reading))
                    },
                    initial: initial,
                    isNegated: isNegated
                )
                result = result.or(value)
            }
        }
        if let stage {
            let holding = TimeConstraint(map.holding(
                StageKey(entity: fluent.entity, start: stage),
                from: point.node,
                to: point.node
            ))
            let held = holding.and(result)
            result = isNegated ? holding.negation().or(held) : held
        }
        
        return [TimeConstraint(point.atoms).and(result)]
    }
    
    /// Each change of the fluent, each lapse, and no change, with where it is the fluent's last change at the instant
    /// the proposition reads it at (AKASHA-1, Refusals), in a stage the reference may mean there; `nil` where it is
    /// not read. A start is not last where a lapse that happens lies at or before the instant (AKASHA-5, Lapses).
    func lastChanges(of fluent: Fluent, stage: String?, at moment: Moment) -> [LastChange]? {
        guard
            map.tracksPersonalTime(of: fluent.entity),
            let point = stageReader.point(of: moment, isNegated: false)
        else {
            return nil
        }
        
        let lines = stageReader.lines(of: fluent.entity, stage: stage, at: point.node, event: nil)
        guard !lines.isEmpty else { return nil }
        
        var base = [TimeConstraint(point.atoms)]
        if let stage {
            base.append(TimeConstraint(map.holding(
                StageKey(entity: fluent.entity, start: stage),
                from: point.node,
                to: point.node
            )))
        }
        var found: [LastChange] = []
        func add(_ change: RecordValue?, _ constraints: [TimeConstraint]) {
            guard !constraints.contains(where: \.alternatives.isEmpty) else { return }
            
            let cases = [base + constraints]
            if let index = found.firstIndex(where: { $0.change == change }) {
                found[index] = LastChange(change: change, cases: found[index].cases + cases)
            } else {
                found.append(LastChange(change: change, cases: cases))
            }
        }
        for (reading, line) in lines {
            guard let line, let changes = changes(of: fluent, on: line) else { return nil }
            
            let budget = WorkBudget.current
            var choicesOfStage: [[PersonalPoint?]] = [[]]
            for candidates in changes.map(\.readings) {
                choicesOfStage = choicesOfStage.flatMap { prefix in candidates.map { prefix + [$0] } }
                guard budget.allows(choicesOfStage.count, upTo: budget.alternatives) else { return nil }
            }
            for choice in choicesOfStage {
                let lapses = zip(changes, choice).map { change, at in change.lapse(at: at) }
                // No change of the fluent lies after `index`'s and at or before the instant.
                func unfollowed(_ index: Int) -> [TimeConstraint] {
                    choice.indices.filter { $0 != index }.map { other in
                        compare(choice[other], choice[index], isStrict: false)
                            .or(compare(reading, choice[other], isStrict: true))
                    }
                }
                for (index, change) in changes.enumerated() {
                    var constraints = [compare(choice[index], reading, isStrict: false)] + unfollowed(index)
                    for (other, lapse) in lapses.enumerated() {
                        guard let lapse else { continue }
                        
                        let after = compare(reading, lapse, isStrict: true)
                        constraints.append(other == index
                            ? after
                            : compare(choice[other], choice[index], isStrict: true).or(after))
                    }
                    add(change.source, constraints)
                    if let lapse = lapses[index], let lasts = change.lasts {
                        add(lasts, [compare(lapse, reading, isStrict: false)] + unfollowed(index))
                    }
                }
                add(nil, choice.map { compare(reading, $0, isStrict: true) })
            }
        }
        
        return found
    }
    
    /// Where the lapse of the effect at `index` of the event, which starts the fluent, happens for it (AKASHA-5,
    /// Lapses), and where it does not, in each stage `stage` and the effect's reference may mean; `.unknown` where it
    /// is not read.
    func lapse(
        of fluent: Fluent,
        stage: String?,
        event: String,
        effect index: Int
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        guard map.tracksPersonalTime(of: fluent.entity) else { return (happens: [.unknown], fails: [.unknown]) }
        
        let node = table.node(.lapse(event, effect: index))
        let end = table.node(.event(event, .end))
        var read: [(happens: [TimeConstraint], fails: TimeConstraint)] = []
        for (reading, line) in Lapse.starts(of: fluent.entity, stage: stage, at: event, node: end, in: map) {
            guard let line, let changes = changes(of: fluent, on: line) else {
                return (happens: [.unknown], fails: [.unknown])
            }
            
            let lapse = Lapse(start: reading, point: PersonalPoint(node: node, origin: reading.origin))
            read.append(lapse.happening(among: changes.filter { $0.lapse != node }.map { change in
                (readings: change.readings, given: TimeConstraint.always, absent: TimeConstraint.never)
            }))
        }
        
        return Lapse.joined(read)
    }
    
    // MARK: - Private
    /// Where the fluent fails at every instant of a window whose instants are one interval (AKASHA-8, Time in
    /// propositions), in each stage the reference may mean there: before its first change it does not hold, or a
    /// change is given at or before the window, and each start lies after the window, or a stop at or after it is
    /// given at or before the window; or another stage holds the instants. A start or stop with more than one reading
    /// may have any of them, each a choice the constraint reads on its own.
    private func failing(_ fluent: Fluent, stage: String?, over window: StageWindow) -> [TimeConstraint] {
        guard map.tracksPersonalTime(of: fluent.entity) else { return [.unknown] }
        
        let initial = choices.initial(fluent, isNegated: true)
        var constraints = [TimeConstraint(window.definitions)]
        for reading in stageReader.readings(of: fluent.entity, stage: stage, in: window) {
            guard let line = map.line(of: reading.key), let changes = changes(of: fluent, on: line) else {
                constraints.append(.unknown)
                continue
            }
            
            func ends(_ changes: [FluentChange]) -> [(reading: PersonalPoint?, given: TimeConstraint)] {
                changes.flatMap { change in change.readings.map { (reading: $0, given: TimeConstraint.always) } }
            }
            let stops = ends(changes.filter { !$0.isStart })
            var stretches = [
                reading.window.misses(from: [nil], absent: initial, ends: ends(changes), isEndedEarlier: true)
            ]
            let hasLapse = changes.contains { $0.lapse != nil }
            for (index, start) in changes.enumerated() where start.isStart {
                guard hasLapse else {
                    stretches.append(reading.window.misses(
                        from: start.readings,
                        absent: .never,
                        ends: stops,
                        isEndedEarlier: false
                    ))
                    continue
                }
                
                for startReading in start.readings {
                    stretches.append(reading.window.misses(
                        from: [startReading],
                        absent: .never,
                        ends: stops + lapses(cutting: index, at: startReading, among: changes),
                        isEndedEarlier: false
                    ))
                }
            }
            for stretch in stretches {
                constraints.append(stretch.or(reading.others))
            }
        }
        
        return constraints
    }
    
    /// The lapses that end the stretch from the start at `index` of `changes`, read as `reading`: its own, and that
    /// of each start not before it, which a lapse of an earlier start never does (AKASHA-5, Lapses). Each start
    /// pre-empts the lapses of those before it, so this holds where the lapse happens.
    private func lapses(
        cutting index: Int,
        at reading: PersonalPoint?,
        among changes: [FluentChange]
    ) -> [(reading: PersonalPoint?, given: TimeConstraint)] {
        var lapses: [(reading: PersonalPoint?, given: TimeConstraint)] = []
        for (other, change) in changes.enumerated() where change.lapse != nil {
            for otherReading in other == index ? [reading] : change.readings {
                guard let lapse = change.lapse(at: otherReading) else { continue }
                
                let given = other == index ? TimeConstraint.always : compare(reading, otherReading, isStrict: false)
                lapses.append((reading: lapse, given: given))
            }
        }
        
        return lapses
    }
    
    /// Where the fluent holds at `point` under one choice of stages, or, negated, where it fails. Over the latest start
    /// at or before the point, a lapse is a stop where it happens (AKASHA-5, Lapses): the lapse of that start, or of a
    /// start at the same instant, where it lies at or before the point, since a later start pre-empts the lapses of
    /// those before it and a stop before a lapse ends the stretch first.
    private func value(
        at point: PersonalPoint,
        changes: [(isStart: Bool, reading: PersonalPoint?, lapse: PersonalPoint?)],
        initial: TimeConstraint,
        isNegated: Bool
    ) -> TimeConstraint {
        let starts = changes.filter(\.isStart)
        let stops = changes.filter { !$0.isStart }.map(\.reading)
        var result = TimeConstraint.never
        if isNegated {
            // Failing, a stop, or the lapse of a start, and no start after it to the point.
            for stop in stops {
                var unbroken = compare(stop, point, isStrict: false)
                for start in starts {
                    let before = compare(start.reading, stop, isStrict: false)
                    unbroken = unbroken.and(before.or(compare(point, start.reading, isStrict: true)))
                }
                result = result.or(unbroken)
            }
            for (index, lapsed) in starts.enumerated() {
                guard let lapse = lapsed.lapse else { continue }
                
                var unbroken = compare(lapse, point, isStrict: false)
                for (other, start) in starts.enumerated() where other != index {
                    let before = compare(start.reading, lapsed.reading, isStrict: false)
                    unbroken = unbroken.and(before.or(compare(point, start.reading, isStrict: true)))
                }
                result = result.or(unbroken)
            }
        } else {
            // Holding, a start and no stop from it to the point, and no lapse of it or of a start not before it.
            for (index, start) in starts.enumerated() {
                var unbroken = compare(start.reading, point, isStrict: false)
                for stop in stops {
                    let before = compare(stop, start.reading, isStrict: true)
                    unbroken = unbroken.and(before.or(compare(point, stop, isStrict: true)))
                }
                for (other, lapsed) in starts.enumerated() {
                    guard let lapse = lapsed.lapse else { continue }
                    
                    let after = compare(point, lapse, isStrict: true)
                    if other == index {
                        unbroken = unbroken.and(after)
                    } else {
                        unbroken = unbroken.and(compare(lapsed.reading, start.reading, isStrict: true).or(after))
                    }
                }
                result = result.or(unbroken)
            }
        }
        var unchanged = initial
        for change in changes {
            unchanged = unchanged.and(compare(point, change.reading, isStrict: true))
        }
        
        return result.or(unchanged)
    }
    
    /// Where `first`'s personal time is at most `second`'s, or less where `isStrict`; `nil` is before every point.
    private func compare(_ first: PersonalPoint?, _ second: PersonalPoint?, isStrict: Bool) -> TimeConstraint {
        guard let first else { return second == nil && isStrict ? .never : .always }
        guard let second else { return .never }
        
        return TimeConstraint([first.atMost(second, isStrict: isStrict)])
    }
    
    /// Its changes on the line: each effect that starts or stops it in a reading of the line, and the entity's
    /// `attributes` or `relations`, where each start of a fluent of its key stops it unless it is the fluent itself
    /// (AKASHA-5, Fluents); `nil` where whether one counts on the line is not known.
    private func changes(of fluent: Fluent, on line: [String?: Set<StageKey>]) -> [FluentChange]? {
        var changes: [FluentChange] = []
        for (id, event, written) in events {
            for (index, effect) in (event.effects ?? []).enumerated() {
                guard
                    let change = effect.change,
                    change.fluent.key == fluent.key,
                    change.isStart || change.fluent == fluent
                else {
                    continue
                }
                
                let isStart = change.isStart && change.fluent == fluent
                guard
                    let readings = stageReader.readings(
                        of: fluent.entity,
                        stage: effect.stage,
                        at: table.node(.event(id, .end)),
                        event: id,
                        on: line
                    )
                else {
                    return nil
                }
                
                if !readings.isEmpty {
                    let pointer = JSONPointer().appending("effects").appending(index)
                    let value = written.indices.contains(index) ? written[index] : .null
                    var lapse: (node: Int, lasts: RecordValue)?
                    if isStart, effect.lasts != nil, case let .object(object) = value, let lasts = object["lasts"] {
                        let source = RecordValue(id: id, field: pointer.appending("lasts"), value: lasts)
                        lapse = (node: table.node(.lapse(id, effect: index)), lasts: source)
                    }
                    let source = RecordValue(id: id, field: pointer, value: value)
                    changes.append(FluentChange(isStart: isStart, readings: readings, source: source, lapse: lapse))
                }
            }
        }
        
        return changes + given(of: fluent)
    }
    
    /// The starts and stops the entity's `attributes` and `relations` give the fluent before every point, an entry
    /// equal to an earlier one giving none of its own.
    private func given(of fluent: Fluent) -> [FluentChange] {
        guard let (entity, relations) = entities[fluent.entity] else { return [] }
        
        var changes: [FluentChange] = []
        for member in entity.attributes?.members ?? [] {
            let given = Fluent.attribute(entity: fluent.entity, key: member.name, value: member.value)
            guard given.key == fluent.key else { continue }
            
            let pointer = JSONPointer().appending("attributes").appending(member.name)
            let source = RecordValue(id: fluent.entity, field: pointer, value: member.value)
            changes.append(FluentChange(isStart: given == fluent, readings: [nil], source: source))
        }
        var seen: [Fluent] = []
        for (index, entry) in (entity.relations ?? []).enumerated() {
            let given = Fluent.relation(
                entity: fluent.entity,
                relation: entry.relation,
                counterpart: entry.counterpart,
                value: entry.value
            )
            guard given.key == fluent.key, !seen.contains(given) else { continue }
            
            seen.append(given)
            let pointer = JSONPointer().appending("relations").appending(index)
            let value = relations.indices.contains(index) ? relations[index] : .null
            let source = RecordValue(id: fluent.entity, field: pointer, value: value)
            changes.append(FluentChange(isStart: given == fluent, readings: [nil], source: source))
        }
        
        return changes
    }
    
    /// The entries of the record's array `field` as it writes them; none where it holds no array there.
    private static func entries(of record: CanonRecord, field: String) -> [JSONValue] {
        guard case let .array(entries) = record.object[field] else { return [] }
        
        return entries
    }
}
