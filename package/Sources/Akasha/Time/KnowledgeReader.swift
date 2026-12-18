//
//  KnowledgeReader.swift
//  Akasha
//

/// Reads knowing and believing as fluents of the entity in its personal order, as `FluentTimeReader` reads fluents,
/// over the line of the point's reading, in which each of its points may have any of its readings. Failing at every
/// instant of a time is read over its window (`StageTimeReader.window(of:)`), as `StageMap.misses` reads it in a stage
/// with lived stretches. It is not read where the line, or whether a way or a stop counts on it, is not known, nor
/// where the time has no window.
struct KnowledgeReader {
    // MARK: - Property
    private let entities: [String]
    private let events: [(id: String, event: Event)]
    private let records: [String: Event]
    /// Each event's object as its record writes it.
    private let written: [String: JSONObject]
    private let stageReader: StageTimeReader
    private let map: StageMap
    private let choices: ChoiceTable
    private let table: PointTable
    private let reader: TimeFormReader
    private let whereabouts: WhereaboutsReader
    private let containment: PlaceContainment
    
    // MARK: - Initializer
    init(
        canon: Canon,
        stageReader: StageTimeReader,
        map: StageMap,
        choices: ChoiceTable,
        table: PointTable,
        reader: TimeFormReader,
        whereabouts: WhereaboutsReader,
        containment: PlaceContainment
    ) {
        var events: [(id: String, event: Event)] = []
        var written: [String: JSONObject] = [:]
        for record in canon.records {
            if let event = record.event {
                events.append((id: record.id, event: event))
                written[record.id] = written[record.id] ?? record.object
            }
        }
        
        self.entities = canon.records.filter { $0.entity != nil }.map(\.id)
        self.events = events
        self.records = Dictionary(events.map { ($0.id, $0.event) }) { first, _ in first }
        self.written = written
        self.stageReader = stageReader
        self.map = map
        self.choices = choices
        self.table = table
        self.reader = reader
        self.whereabouts = whereabouts
        self.containment = containment
    }
    
    // MARK: - Public
    /// Each source a `learns` effect of the event gives puts its point, the event's end, no earlier than the start of
    /// the event it names, or of each event the proposition names, but one with `way`, an explained learning, and one
    /// with `from`, which is held through the teller instead. An event selector picks only events that start no later
    /// than that end. Each `tells` or `uses` way of the event is held to the coming to know it rests on (`resting`),
    /// with the definitions its points read (`points(of:by:on:definitions:)`).
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var known: [String] = []
        var ways: [(reference: EventReference, knowledge: Knowledge)] = []
        func append(_ entity: String, stage: String?, field: JSONPointer, knowledge: Knowledge) {
            let reference = EventReference(entity: entity, stage: stage, event: id, field: field, from: start, to: end)
            ways.append((reference: reference, knowledge: knowledge))
        }
        for (index, effect) in (event.effects ?? []).enumerated() {
            let field = JSONPointer().appending("effects").appending(index).appending("from")
            switch effect {
            case let .learns(_, _, .event(learned), from, way, false, _):
                if let from {
                    append(from.entity, stage: from.stage, field: field, knowledge: .event(learned))
                } else if way == nil {
                    known.append(learned)
                }
                
            case let .learns(_, _, .proposition(proposition), from, way, false, _):
                if let from {
                    append(from.entity, stage: from.stage, field: field, knowledge: .proposition(proposition))
                } else if way == nil {
                    known += named(by: proposition)
                }
                
            default:
                continue
            }
        }
        for (index, use) in (event.uses ?? []).enumerated() {
            let field = JSONPointer().appending("uses").appending(index)
            append(use.entity, stage: use.stage, field: field, knowledge: use.knowledge)
        }
        
        let bounds = known.map { learned in
            TimeConstraint([.difference(from: end, to: table.node(.event(learned, .start)), most: Bound(0))])
        }
        
        var definitions: [TimeConstraint] = []
        let rested = ways.map { way in
            let lines = stageReader.lines(of: way.reference, at: start)
            
            return resting(of: way.knowledge, by: way.reference.entity, lines: lines, definitions: &definitions)
        }
        
        return bounds + rested + definitions
    }
    
    /// The propositions the event asserts as a statement does: that of each `learns` effect without `ends`, and of each
    /// `uses` entry.
    func asserted(by event: Event) -> [Proposition] {
        var asserted: [Proposition] = []
        for effect in event.effects ?? [] {
            if case let .learns(_, _, .proposition(proposition), _, _, false, _) = effect {
                asserted.append(proposition)
            }
        }
        for use in event.uses ?? [] {
            if case let .proposition(proposition) = use.knowledge {
                asserted.append(proposition)
            }
        }
        
        return asserted
    }
    
    /// Where the entity knows what is known at `moment`, or, negated, where it does not; without an entity, where some
    /// entity but those of `except` does, or none does. `truth` is where the known proposition holds, or where it fails
    /// when negated, and `nil` for an event. `.unknown` where it is not read. With the definitions its points read.
    func constraints(
        of entity: String?,
        stage: String?,
        knowledge: Knowledge,
        at moment: Moment,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool
    ) -> [TimeConstraint] {
        var definitions: [TimeConstraint] = []
        if isNegated, case .time = moment {
            guard let window = stageReader.window(of: moment) else { return [.unknown] }
            
            let failed = failing(of: entity, stage: stage, over: window, except: except, truth: truth) {
                missing(knowledge, by: $0, over: $2, in: $1, line: $3, definitions: &definitions)
            }
            
            return failed + definitions
        }
        
        let read = read(of: entity, stage: stage, at: moment, except: except, truth: truth, isNegated: isNegated) {
            knowing(knowledge, by: $0, reading: $1, line: $2, isNegated: isNegated, definitions: &definitions)
        }
        
        return read + definitions
    }
    
    /// Where the entity believes the proposition at `moment`, or, negated, where it does not; without an entity, where
    /// some entity but those of `except` does, or none does. `.unknown` where it is not read.
    func constraints(
        of entity: String?,
        stage: String?,
        believing proposition: Proposition,
        at moment: Moment,
        except: [String],
        isNegated: Bool
    ) -> [TimeConstraint] {
        if isNegated, case .time = moment {
            guard let window = stageReader.window(of: moment) else { return [.unknown] }
            
            return failing(of: entity, stage: stage, over: window, except: except, truth: nil) {
                stretches(
                    points: points(believing: proposition, by: $0, on: $3),
                    instant: choices.instant(believing: proposition, by: $0),
                    named: [],
                    by: $0,
                    over: $2,
                    in: $1,
                    line: $3
                )
            }
        }
        
        return read(of: entity, stage: stage, at: moment, except: except, truth: nil, isNegated: isNegated) {
            fluent(
                points: points(believing: proposition, by: $0, on: $2),
                instant: choices.instant(believing: proposition, by: $0),
                named: [],
                by: $0,
                reading: $1,
                line: $2,
                isNegated: isNegated
            )
        }
    }
    
    /// Each start and stop of the entity knowing what is known, each lapse, and no change, with where it is the last at
    /// the instant read at `moment`, in a stage the reference may mean there, and the definitions its points read in
    /// each case; `nil` where it is not read.
    func lastChanges(
        of entity: String,
        stage: String?,
        knowing knowledge: Knowledge,
        at moment: Moment
    ) -> [LastChange]? {
        var definitions: [TimeConstraint] = []
        let rule = LastChangeRule(stageReader: stageReader, map: map)
        let found = rule.lastChanges(of: entity, stage: stage, at: moment) { line in
            points(of: knowledge, by: entity, on: line, definitions: &definitions)?.compactMap(\.change)
        }
        
        return found?.map { last in LastChange(change: last.change, cases: last.cases.map { $0 + definitions }) }
    }
    
    /// Each start and stop of the entity believing the proposition, each lapse, and no change, with where it is the
    /// last at the instant read at `moment`, in a stage the reference may mean there; `nil` where it is not read.
    func lastChanges(
        of entity: String,
        stage: String?,
        believing proposition: Proposition,
        at moment: Moment
    ) -> [LastChange]? {
        LastChangeRule(stageReader: stageReader, map: map).lastChanges(of: entity, stage: stage, at: moment) { line in
            points(believing: proposition, by: entity, on: line)?.compactMap(\.change)
        }
    }
    
    /// The events a proposition names: those whose ids it holds, itself or in a proposition inside it, as the `event`
    /// of a `did`, `knows` or `says`, a `stage`, the `a` or `b` of a `precedes`, or an anchor, alone or inside a time.
    func named(by proposition: Proposition) -> [String] {
        var named: [String] = []
        func noteEvent(_ event: String?) {
            if let event, !named.contains(event) {
                named.append(event)
            }
        }
        func noteTime(_ time: Time) {
            for form in time.forms {
                switch form {
                case let .offset(_, anchor, _, _, _), let .bound(_, anchor):
                    noteEvent(anchor.event)
                    
                default:
                    break
                }
            }
        }
        func noteMoment(_ moment: Moment) {
            switch moment {
            case let .anchor(anchor):
                noteEvent(anchor.event)
                
            case let .time(time):
                noteTime(time)
                
            case let .span(from, to):
                for point in [from, to] {
                    if case let .event(event, _) = point {
                        noteEvent(event)
                    } else if case let .entry(event, _, _) = point {
                        noteEvent(event)
                    }
                }
            }
        }
        func visit(_ proposition: Proposition) {
            switch proposition {
            case let .did(_, stage, event, _):
                noteEvent(event)
                noteEvent(stage)
                
            case let .says(_, stage, that, event):
                noteEvent(event)
                noteEvent(stage)
                visit(that)
                
            case let .knows(_, stage, knowledge, at, _):
                noteEvent(stage)
                noteMoment(at)
                switch knowledge {
                case let .event(event):
                    noteEvent(event)
                    
                case let .proposition(inner):
                    visit(inner)
                }
                
            case let .believes(_, stage, that, at, _):
                noteEvent(stage)
                noteMoment(at)
                visit(that)
                
            case let .located(_, stage, _, at), let .exists(_, stage, at), let .age(_, stage, _, at, _),
                let .fluent(_, stage, at):
                noteEvent(stage)
                noteMoment(at)
                
            case let .lived(_, stage, from, to, _):
                noteEvent(stage)
                noteEvent(from.event)
                noteEvent(to.event)
                
            case let .elapsed(from, to, _):
                noteEvent(from.event)
                noteEvent(to.event)
                
            case let .precedes(earlier, later):
                noteEvent(earlier)
                noteEvent(later)
                
            case let .when(point, time):
                noteEvent(point.event)
                noteTime(time)
                
            case let .not(inner), let .holdsIn(_, inner):
                visit(inner)
                
            case .text:
                break
            }
        }
        visit(proposition)
        
        return named
    }
    
    /// Where the lapse of the `learns` effect at `index` of the event happens for knowing `knowledge`, and where it
    /// does not, each with the definitions its points read; `.unknown` where it is not read. A way is not a change of
    /// knowing.
    func lapse(
        of event: String,
        effect index: Int,
        by entity: String,
        stage: String?,
        knowing knowledge: Knowledge
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        var definitions: [TimeConstraint] = []
        let read = lapse(of: event, effect: index, by: entity, stage: stage) { line in
            points(of: knowledge, by: entity, on: line, definitions: &definitions)
        }
        
        return (happens: read.happens + definitions, fails: read.fails + definitions)
    }
    
    /// Where the lapse of the `believes` effect at `index` of the event happens for believing `proposition`, and where
    /// it does not; `.unknown` where it is not read.
    func lapse(
        of event: String,
        effect index: Int,
        by entity: String,
        stage: String?,
        believing proposition: Proposition
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        lapse(of: event, effect: index, by: entity, stage: stage) { line in
            points(believing: proposition, by: entity, on: line)
        }
    }
    
    // MARK: - Private
    /// The lapse of the start at `index` of the event among the changes `points` gives on a line, in each stage the
    /// reference may mean there; the start counts where its `given` holds. `.unknown` where it is not read.
    private func lapse(
        of event: String,
        effect index: Int,
        by entity: String,
        stage: String?,
        points: ([String?: Set<StageKey>]) -> [KnowingPoint]?
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        let unknown = (happens: [TimeConstraint.unknown], fails: [TimeConstraint.unknown])
        let node = table.node(.lapse(event, effect: index))
        let end = table.node(.event(event, .end))
        let reference = EventReference(
            entity: entity,
            stage: stage,
            event: event,
            field: JSONPointer().appending("effects").appending(index),
            from: table.node(.event(event, .start)),
            to: end
        )
        var reads: [(happens: [TimeConstraint], fails: TimeConstraint)] = []
        for (reading, line) in stageReader.lines(of: reference, at: end) {
            guard let line, let found = points(line) else { return unknown }
            
            let meant = TimeConstraint(formula: reading.condition)
            // The start counts once in each branch of the line its event holds in, and is absent where it is in none.
            let owns = found.filter { $0.lapse == node }
            guard let own = owns.first else {
                reads.append((happens: [.never], fails: meant))
                continue
            }
            
            let absent = owns.dropFirst().reduce(own.absent) { $0.and($1.absent) }
            
            let others = found.filter { $0.kind != .way && $0.lapse != node }.map { point in
                (readings: point.readings.map { Optional($0) }, given: point.given, absent: point.absent)
            }
            let happening = Lapse(start: reading, point: reading.moved(to: node))
                .happening(among: others)
            reads.append((
                happens: [meant] + happening.happens + [own.given],
                fails: meant.and(happening.fails.or(absent))
            ))
        }
        
        return Lapse.joined(reads)
    }
    
    /// The fluent `fluent` gives of an entity at a point it may read, with the line of its reading, read at `moment`
    /// for `entity`, or for some entity but those of `except` where it is `nil`. `truth` is conjoined, or, negated,
    /// disjoined. A fluent not read is `.unknown`.
    private func read(
        of entity: String?,
        stage: String?,
        at moment: Moment,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool,
        fluent: (String, PersonalPoint, [String?: Set<StageKey>]) -> TimeConstraint?
    ) -> [TimeConstraint] {
        guard let point = stageReader.point(of: moment, isNegated: isNegated) else { return [.unknown] }
        guard let entity else {
            return some(at: point, except: except, truth: truth, isNegated: isNegated, fluent: fluent)
        }
        let lines = stageReader.lines(of: entity, stage: stage, at: point.node)
        guard !lines.isEmpty || stage != nil else { return [.unknown] }
        
        var value = TimeConstraint.never
        for (reading, line) in lines {
            guard let line, let read = fluent(entity, reading, line) else { return [.unknown] }
            
            value = value.or(TimeConstraint(formula: reading.condition).and(read))
        }
        var result = truth.map { isNegated ? $0.or(value) : $0.and(value) } ?? value
        guard !result.isAlways else { return [] }
        
        if let stage {
            let holding = TimeConstraint(map.holding(
                StageKey(entity: entity, start: stage),
                from: point.node,
                to: point.node
            ))
            result = isNegated ? holding.negation().or(result) : holding.and(result)
        }
        
        return [TimeConstraint(point.atoms).and(result)]
    }
    
    /// Some entity but those of `except` holds the fluent read in a stage of it that holds the point: one alternative
    /// for each stage of each entity. Negated, none does: one constraint for each stage, that it does not hold the
    /// point, the fluent fails in it or `truth` holds. A stage not read is `.unknown` there.
    private func some(
        at point: StagePoint,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool,
        fluent: (String, PersonalPoint, [String?: Set<StageKey>]) -> TimeConstraint?
    ) -> [TimeConstraint] {
        var held = TimeConstraint.never
        var failing: [TimeConstraint] = []
        for entity in entities where !except.contains(entity) {
            for key in map.stages(meant: entity, stage: nil, at: nil) {
                let holding = TimeConstraint(map.holding(key, from: point.node, to: point.node))
                let personal = map.personal(at: point.node, in: key)
                let read = map.lines(of: key).flatMap { lines in
                    lines.reduce(TimeConstraint?.some(.never)) { read, line in
                        let value = personal.reduce(TimeConstraint?.some(.never)) { value, personal in
                            guard let value, let read = fluent(entity, personal, line.stages) else { return nil }
                            
                            return value.or(read)
                        }
                        guard let read, let value else { return nil }
                        
                        return read.or(TimeConstraint(formula: line.condition).and(value))
                    }
                }
                if isNegated {
                    let outside = holding.negation().or(read ?? .unknown)
                    let failed = truth.map { $0.or(outside) } ?? outside
                    if !failed.isAlways {
                        failing.append(failed)
                    }
                } else {
                    held = held.or(holding.and(read ?? .unknown))
                }
            }
        }
        guard !isNegated else { return failing }
        
        let value = truth.map { $0.and(held) } ?? held
        let placed = TimeConstraint(point.atoms).and(value)
        guard !placed.isAlways else { return [] }
        
        return [placed]
    }
    
    /// Where the fluent `missing` gives fails at every instant of a window, for `entity` or, where it is `nil`, for
    /// every entity but those of `except`, in each stage the reference reads there, in world time or out of it
    /// (`StageTimeReader.personalReadings(of:stage:in:)`), or every stage without an entity.
    /// `truth`, where the known proposition fails, is disjoined to each constraint. An entity or stage not read is
    /// `.unknown` there.
    private func failing(
        of entity: String?,
        stage: String?,
        over window: StageWindow,
        except: [String],
        truth: TimeConstraint?,
        missing: (String, StageKey, StageWindow, [String?: Set<StageKey>]) -> [DefinitionalForm]?
    ) -> [TimeConstraint] {
        var constraints = [TimeConstraint(window.definitions)]
        var readings: [(entity: String, key: StageKey, window: StageWindow, others: DefinitionalForm)] = []
        for other in entity.map({ [$0] }) ?? entities where !except.contains(other) {
            if entity != nil {
                readings += stageReader.personalReadings(of: other, stage: stage, in: window).map { reading in
                    (entity: other, key: reading.key, window: reading.window, others: reading.others)
                }
            } else {
                for key in map.stages(meant: other, stage: nil, at: nil) {
                    guard let frame = map.frames[key] else { continue }
                    
                    readings.append((
                        entity: other,
                        key: key,
                        window: window.within(frame),
                        others: DefinitionalForm(.never)
                    ))
                }
            }
        }
        for reading in readings {
            let lines = map.lines(of: reading.key) ?? []
            let missed = lines.compactMap { missing(reading.entity, reading.key, reading.window, $0.stages) }
            var forms = [DefinitionalForm(.unknown)]
            if !lines.isEmpty, missed.count == lines.count {
                forms = lines.count == 1
                    ? missed[0]
                    : [zip(lines, missed).reduce(DefinitionalForm(.never)) { $0.or($1.0.conjoined($1.1)) }]
            }
            for form in forms {
                let outside = form.or(reading.others)
                let failed = truth.map { DefinitionalForm($0).or(outside) } ?? outside
                if !failed.constraint.isAlways {
                    constraints += failed.constraints
                }
            }
        }
        
        return constraints
    }
    
    /// Where the entity does not know at any instant of the window, read in one stage on `line`; `nil` where it is not
    /// read. Knowing that a `did` of an event holds where the entity knows the event, too, so neither may hold.
    private func missing(
        _ knowledge: Knowledge,
        by entity: String,
        over window: StageWindow,
        in key: StageKey,
        line: [String?: Set<StageKey>],
        definitions: inout [TimeConstraint]
    ) -> [DefinitionalForm]? {
        func reading(_ knowledge: Knowledge, named: [String]) -> [DefinitionalForm]? {
            stretches(
                points: points(of: knowledge, by: entity, on: line, definitions: &definitions),
                instant: choices.instant(of: knowledge, by: entity),
                named: named,
                hasInstant: hasInstant(knowledge),
                by: entity,
                over: window,
                in: key,
                line: line
            )
        }
        switch knowledge {
        case let .event(event):
            return reading(knowledge, named: [event])
            
        case let .proposition(proposition):
            let own = reading(knowledge, named: named(by: proposition))
            guard case let .did(_, _, event, _) = proposition else { return own }
            
            let known = reading(.event(event), named: [event])
            guard own != nil || known != nil else { return nil }
            
            return (own ?? [DefinitionalForm(.unknown)]) + (known ?? [DefinitionalForm(.unknown)])
        }
    }
    
    /// Where knowing or believing misses the window, read in one stage on `line`: each start given lies after it, or
    /// a stop at or after the start is given at or before it; and there is no instant of coming to know or believe
    /// before the first change, it lies in no reading of the line or before the start of an event of `named`, or it
    /// lies after the window, or a change is given at or before it or the window. A point with more than one reading
    /// may have any of them, each a choice the constraint reads on its own. `nil` where the points are not read.
    private func stretches(
        points: [KnowingPoint]?,
        instant coming: (node: Int, truth: Int),
        named: [String],
        hasInstant: Bool = true,
        by entity: String,
        over window: StageWindow,
        in key: StageKey,
        line: [String?: Set<StageKey>]
    ) -> [DefinitionalForm]? {
        guard let points else { return nil }
        
        func ends(_ kinds: [KnowingKind]) -> [(reading: PersonalPoint?, given: TimeConstraint)] {
            points.filter { kinds.contains($0.kind) }.flatMap { point in
                point.readings.map { (reading: Optional($0), given: point.given) }
            }
        }
        let stops = ends([.stop])
        var result: [DefinitionalForm] = []
        let hasLapse = points.contains { $0.lapse != nil }
        for (index, start) in points.enumerated() where start.kind == .start {
            guard hasLapse else {
                result += map.misses(
                    window,
                    in: key,
                    from: start.readings,
                    absent: start.absent,
                    ends: stops,
                    isEndedEarlier: false,
                    reader: reader
                )
                continue
            }
            
            for reading in start.readings {
                result += map.misses(
                    window,
                    in: key,
                    from: [reading],
                    absent: start.absent,
                    ends: stops + lapses(cutting: index, at: reading, among: points),
                    isEndedEarlier: false,
                    reader: reader
                )
            }
        }
        guard hasInstant else { return result }
        
        let instants = instants(of: entity, at: coming.node, on: line)
        let held = instants.map(\.holding).reduce(TimeConstraint.never) { $0.or($1) }
        let bounds = TimeConstraint(named.map { event in
            .difference(from: coming.node, to: table.node(.event(event, .start)), most: Bound(0))
        })
        let absent = choices.truth(of: coming.truth, isNegated: true)
            .or(held.negation())
            .or(bounds.negation())
        result += map.misses(
            window,
            in: key,
            from: instants.map(\.reading),
            absent: absent,
            ends: ends([.start, .stop]),
            isEndedEarlier: true,
            reader: reader
        )
        
        return result
    }
    
    /// Where a `tells` or `uses` way at one of `lines` rests on a coming to know: a start or stop of the entity knowing
    /// it is given on the way's line at or before the way, or, before the first change, the instant lies in a reading
    /// of the line that holds it, at or before the way and not before the start of any event the known names. Knowing a
    /// `did` rests on coming to know it or its event, as knowing an event is knowing each `did` of it that is true, and
    /// the way asserts this one.
    private func resting(
        of knowledge: Knowledge,
        by entity: String,
        lines: [(point: PersonalPoint, line: [String?: Set<StageKey>]?)],
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint {
        switch knowledge {
        case let .event(event):
            return resting(of: knowledge, named: [event], by: entity, lines: lines, definitions: &definitions)
            
        case let .proposition(proposition):
            let names = named(by: proposition)
            let own = resting(of: knowledge, named: names, by: entity, lines: lines, definitions: &definitions)
            guard case let .did(_, _, event, _) = proposition else { return own }
            
            let known = resting(of: .event(event), named: [event], by: entity, lines: lines, definitions: &definitions)
            
            return own.or(known)
        }
    }
    
    /// Where the way rests on coming to know `knowledge`, which is not before the start of any event in `named`;
    /// `unknown` where it is not read.
    private func resting(
        of knowledge: Knowledge,
        named: [String],
        by entity: String,
        lines: [(point: PersonalPoint, line: [String?: Set<StageKey>]?)],
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint {
        guard !lines.isEmpty else { return .unknown }
        
        let coming = choices.instant(of: knowledge, by: entity)
        let exists = hasInstant(knowledge) ? choices.truth(of: coming.truth, isNegated: false) : .never
        let bounds = TimeConstraint(named.map { event in
            .difference(from: coming.node, to: table.node(.event(event, .start)), most: Bound(0))
        })
        var result = TimeConstraint.never
        for (way, line) in lines {
            guard let line, let points = points(of: knowledge, by: entity, on: line, definitions: &definitions) else {
                return .unknown
            }
            
            for change in points where change.kind != .way {
                for reading in change.readings {
                    result = result.or(change.given.and(compare(reading, way, isStrict: false)))
                }
            }
            for instant in instants(of: entity, at: coming.node, on: line) {
                let reached = compare(instant.reading, way, isStrict: false)
                result = result.or(exists.and(instant.holding).and(bounds).and(reached))
            }
        }
        
        return result
    }
    
    /// Where the entity knows at `point`, read on `line`, or where it does not when negated; `nil` where it is not
    /// read. Knowing that a `did` of an event holds where the entity knows the event, too.
    private func knowing(
        _ knowledge: Knowledge,
        by entity: String,
        reading point: PersonalPoint,
        line: [String?: Set<StageKey>],
        isNegated: Bool,
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint? {
        func reading(_ knowledge: Knowledge, named: [String]) -> TimeConstraint? {
            fluent(
                points: points(of: knowledge, by: entity, on: line, definitions: &definitions),
                instant: choices.instant(of: knowledge, by: entity),
                named: named,
                hasInstant: hasInstant(knowledge),
                by: entity,
                reading: point,
                line: line,
                isNegated: isNegated
            )
        }
        switch knowledge {
        case let .event(event):
            return reading(knowledge, named: [event])
            
        case let .proposition(proposition):
            let own = reading(knowledge, named: named(by: proposition))
            guard case let .did(_, _, event, _) = proposition else { return own }
            
            let known = reading(.event(event), named: [event])
            guard own != nil || known != nil else { return nil }
            
            let first = own ?? .unknown
            let second = known ?? .unknown
            
            return isNegated ? first.and(second) : first.or(second)
        }
    }
    
    /// Where the entity's knowing or believing holds at `point`, read on `line`, or where it fails when negated; `nil`
    /// where it is not read. `points` are its changes and ways, `nil` where they are not read, `coming` the nodes of
    /// its coming to know or believe before the first change, which there is not where `hasInstant` is false, and
    /// `named` the events whose starts that instant is not before.
    private func fluent(
        points: [KnowingPoint]?,
        instant coming: (node: Int, truth: Int),
        named: [String],
        hasInstant: Bool = true,
        by entity: String,
        reading point: PersonalPoint,
        line: [String?: Set<StageKey>],
        isNegated: Bool
    ) -> TimeConstraint? {
        guard let points else { return nil }
        
        let instants = instants(of: entity, at: coming.node, on: line)
        let bounds = TimeConstraint(named.map { event in
            .difference(from: coming.node, to: table.node(.event(event, .start)), most: Bound(0))
        })
        let exists = hasInstant
            ? choices.truth(of: coming.truth, isNegated: isNegated)
            : (isNegated ? TimeConstraint.always : .never)
        guard !instants.isEmpty, points.allSatisfy({ !$0.readings.isEmpty }) else { return nil }
        
        var initial = TimeConstraint.never
        for instant in instants {
            if isNegated {
                initial = initial.or(exists.or(instant.holding.and(compare(point, instant.reading, isStrict: true))))
            } else {
                let reached = compare(instant.reading, point, isStrict: false)
                initial = initial.or(exists.and(instant.holding).and(bounds).and(reached))
            }
        }
        let unchanged = unchanged(at: point, points: points, isNegated: isNegated)
        let changed = changed(at: point, points: points, isNegated: isNegated)
        
        return changed.or(unchanged.and(initial))
    }
    
    /// The lapses that end the stretch from the start at `index` of `points`, read as `reading`: its own, and that of
    /// each start given not before it, which a lapse of an earlier start never does.
    private func lapses(
        cutting index: Int,
        at reading: PersonalPoint,
        among points: [KnowingPoint]
    ) -> [(reading: PersonalPoint?, given: TimeConstraint)] {
        var lapses: [(reading: PersonalPoint?, given: TimeConstraint)] = []
        for (other, point) in points.enumerated() where point.lapse != nil {
            for otherReading in other == index ? [reading] : point.readings {
                guard let lapse = point.lapse(at: otherReading) else { continue }
                
                let given = other == index
                    ? TimeConstraint.always
                    : point.given.and(compare(reading, otherReading, isStrict: false))
                lapses.append((reading: lapse, given: given))
            }
        }
        
        return lapses
    }
    
    /// Holding, a start given at or before `point` and no stop given from it to `point`; failing, a stop given at or
    /// before `point` and no start given after it and at or before `point`, each point at any of its readings. A start
    /// and a stop at one personal time leave it stopped. Over the latest start given at or before the point, a lapse is
    /// a stop where it happens: the lapse of that start, or of a start at the same instant, where it lies at or before
    /// the point, since a later start pre-empts the lapses of those before it and a stop before a lapse ends it first.
    private func changed(at point: PersonalPoint, points: [KnowingPoint], isNegated: Bool) -> TimeConstraint {
        let (lastKind, breakKind) = isNegated ? (KnowingKind.stop, KnowingKind.start) : (KnowingKind.start, .stop)
        var result = TimeConstraint.never
        for (index, last) in points.enumerated() where last.kind == lastKind {
            for reading in last.readings {
                var unbroken = last.given.and(compare(reading, point, isStrict: false))
                if !isNegated, let lapse = last.lapse(at: reading) {
                    unbroken = unbroken.and(compare(point, lapse, isStrict: true))
                }
                for (other, broken) in points.enumerated() where other != index {
                    unbroken = unbroken.and(some(of: broken) { brokenReading in
                        var outside = TimeConstraint.always
                        if broken.kind == breakKind {
                            outside = broken.absent
                                .or(compare(brokenReading, reading, isStrict: !isNegated))
                                .or(compare(point, brokenReading, isStrict: true))
                        }
                        if !isNegated, let lapse = broken.lapse(at: brokenReading) {
                            let before = broken.absent.or(compare(brokenReading, reading, isStrict: true))
                            outside = outside.and(before.or(compare(point, lapse, isStrict: true)))
                        }
                        
                        return outside
                    })
                }
                result = result.or(unbroken)
            }
        }
        guard isNegated else { return result }
        
        for (index, lapsed) in points.enumerated() {
            for reading in lapsed.readings {
                guard let lapse = lapsed.lapse(at: reading) else { continue }
                
                var unbroken = lapsed.given.and(compare(lapse, point, isStrict: false))
                for (other, start) in points.enumerated() where start.kind == .start && other != index {
                    unbroken = unbroken.and(some(of: start) { startReading in
                        start.absent
                            .or(compare(startReading, reading, isStrict: false))
                            .or(compare(point, startReading, isStrict: true))
                    })
                }
                result = result.or(unbroken)
            }
        }
        
        return result
    }
    
    /// No change given at or before `point`, and, when failing, no `tells` or `uses` way either.
    private func unchanged(at point: PersonalPoint, points: [KnowingPoint], isNegated: Bool) -> TimeConstraint {
        var result = TimeConstraint.always
        for other in points where isNegated || other.kind != .way {
            result = result.and(other.absent.or(some(of: other) { compare(point, $0, isStrict: true) }))
        }
        
        return result
    }
    
    /// Where some reading of the point meets `constraint`.
    private func some(of point: KnowingPoint, _ constraint: (PersonalPoint) -> TimeConstraint) -> TimeConstraint {
        point.readings.reduce(TimeConstraint.never) { $0.or(constraint($1)) }
    }
    
    private func compare(_ first: PersonalPoint, _ second: PersonalPoint, isStrict: Bool) -> TimeConstraint {
        first.isAtMost(second, isStrict: isStrict)
    }
    
    /// Each way and stop of the entity knowing it that counts on the line; `nil` where the known event is not one, or
    /// where whether one counts on the line is not known. The definitions of the nodes an event selector's `located`
    /// reads for a point counted go to `definitions`, as the points' constraints combine under connectives.
    private func points(
        of knowledge: Knowledge,
        by entity: String,
        on line: [String?: Set<StageKey>],
        definitions: inout [TimeConstraint]
    ) -> [KnowingPoint]? {
        var points: [KnowingPoint] = []
        func note(
            _ kind: KnowingKind,
            _ reference: EventReference,
            at node: Int,
            given: DefinitionalForm = DefinitionalForm(.always),
            absent: DefinitionalForm = DefinitionalForm(.never),
            source: RecordValue? = nil,
            lapse: (node: Int, lasts: RecordValue)? = nil
        ) -> Bool {
            guard let reads = stageReader.readings(of: reference, at: node, on: line) else { return false }
            
            let counted = reads.filter { !$0.readings.isEmpty }
            for read in counted {
                points.append(KnowingPoint(
                    kind: kind,
                    readings: read.readings,
                    given: given.constraint,
                    absent: absent.constraint.or(read.absent),
                    source: source,
                    lapse: lapse
                ))
            }
            if !counted.isEmpty {
                definitions += given.definitions + absent.definitions
            }
            
            return true
        }
        if case let .event(known) = knowledge {
            guard let event = records[known] else { return nil }
            
            let start = table.node(.event(known, .start))
            let end = table.node(.event(known, .end))
            for (index, participant) in (event.participants ?? []).enumerated()
            where participant.entity == entity && participant.knows {
                let node = participant.from == nil ? start : table.node(.entry(known, index: index, .start))
                let reference = EventReference(
                    entity: entity,
                    stage: participant.stage,
                    event: known,
                    field: JSONPointer().appending("participants").appending(index),
                    from: node,
                    to: participant.to == nil ? end : table.node(.entry(known, index: index, .end))
                )
                let source = source(known, field: "participants", index: index)
                guard note(.start, reference, at: node, source: source) else { return nil }
            }
            if event.isPublic {
                for branch in map.branches(of: known) {
                    for key in map.reading(in: branch).stages(meant: entity, stage: nil, at: nil)
                    where line[branch]?.contains(key) == true {
                        let readings = map.reading(in: branch).personal(at: end, in: key)
                        guard !readings.isEmpty else { continue }
                        
                        let holding = TimeConstraint(map.holding(key, in: branch, from: end, to: end))
                        points.append(KnowingPoint(
                            kind: .start,
                            readings: readings,
                            given: holding,
                            absent: holding.negation(),
                            source: source(known, field: "public")
                        ))
                    }
                }
            }
        }
        for (id, event) in events {
            let start = table.node(.event(id, .start))
            let end = table.node(.event(id, .end))
            for (index, effect) in (event.effects ?? []).enumerated() {
                guard
                    case let .learns(learner, stage, learning, from, _, ends, lasts) = effect,
                    let picked = picking(learning, of: knowledge, at: id, ends: ends)
                else {
                    continue
                }
                let field = JSONPointer().appending("effects").appending(index)
                if learner == entity {
                    let kind: KnowingKind = ends ? .stop : .start
                    let reference = EventReference(
                        entity: entity,
                        stage: stage,
                        event: id,
                        field: field,
                        from: start,
                        to: end
                    )
                    let source = source(id, field: "effects", index: index)
                    guard
                        note(
                            kind,
                            reference,
                            at: end,
                            given: picked.given,
                            absent: picked.absent,
                            source: source,
                            lapse: lapse(of: source, effect: index, lasts: lasts)
                        )
                    else {
                        return nil
                    }
                }
                if let from, from.entity == entity {
                    let reference = EventReference(
                        entity: entity,
                        stage: from.stage,
                        event: id,
                        field: field.appending("from"),
                        from: start,
                        to: end
                    )
                    guard note(.way, reference, at: start, given: picked.given, absent: picked.absent) else {
                        return nil
                    }
                }
            }
            for (index, use) in (event.uses ?? []).enumerated() {
                guard use.entity == entity, use.knowledge == knowledge else { continue }
                
                let field = JSONPointer().appending("uses").appending(index)
                let reference = EventReference(
                    entity: entity,
                    stage: use.stage,
                    event: id,
                    field: field,
                    from: start,
                    to: end
                )
                guard note(.way, reference, at: start) else { return nil }
            }
        }
        
        return points
    }
    
    /// Each start and stop of the entity believing the proposition that counts on the line: the end of each event with
    /// a `believes` effect of the entity whose claim is equal to it, a stop where the effect has `ends` and a start
    /// with its lapse where it has `lasts`, in the stages the effect's reference may mean; `nil` where whether one
    /// counts on the line is not known.
    private func points(
        believing proposition: Proposition,
        by entity: String,
        on line: [String?: Set<StageKey>]
    ) -> [KnowingPoint]? {
        var points: [KnowingPoint] = []
        for (id, event) in events {
            for (index, effect) in (event.effects ?? []).enumerated() {
                guard
                    case let .believes(believer, stage, claim, ends, lasts) = effect,
                    believer == entity,
                    claim == proposition
                else {
                    continue
                }
                
                let end = table.node(.event(id, .end))
                let reference = EventReference(
                    entity: entity,
                    stage: stage,
                    event: id,
                    field: JSONPointer().appending("effects").appending(index),
                    from: table.node(.event(id, .start)),
                    to: end
                )
                guard let reads = stageReader.readings(of: reference, at: end, on: line) else {
                    return nil
                }
                
                let source = source(id, field: "effects", index: index)
                for read in reads where !read.readings.isEmpty {
                    points.append(KnowingPoint(
                        kind: ends ? .stop : .start,
                        readings: read.readings,
                        absent: read.absent,
                        source: source,
                        lapse: lapse(of: source, effect: index, lasts: lasts)
                    ))
                }
            }
        }
        
        return points
    }
    
    /// The value the event's record writes at `field`, or at its entry `index` there; `null` where it writes none.
    private func source(_ id: String, field: String, index: Int? = nil) -> RecordValue {
        let pointer = JSONPointer().appending(field)
        let value = written[id]?[field] ?? .null
        guard let index else { return RecordValue(id: id, field: pointer, value: value) }
        
        guard case let .array(entries) = value, entries.indices.contains(index) else {
            return RecordValue(id: id, field: pointer.appending(index), value: .null)
        }
        
        return RecordValue(id: id, field: pointer.appending(index), value: entries[index])
    }
    
    /// The node of the lapse of the effect `source` writes at `index` of its event, and its `lasts` as written, where
    /// it holds `lasts`.
    private func lapse(
        of source: RecordValue,
        effect index: Int,
        lasts: SpanRange?
    ) -> (node: Int, lasts: RecordValue)? {
        guard lasts != nil, case let .object(effect) = source.value, let written = effect["lasts"] else { return nil }
        
        return (
            node: table.node(.lapse(source.id, effect: index)),
            lasts: RecordValue(id: source.id, field: source.field.appending("lasts"), value: written)
        )
    }
    
    /// The instant at `node` read in each reading of the line, and where that reading holds it.
    private func instants(
        of entity: String,
        at node: Int,
        on line: [String?: Set<StageKey>]
    ) -> [(reading: PersonalPoint, holding: TimeConstraint)] {
        map.branches.flatMap { branch in
            let read = map.reading(in: branch)
            
            return read.stages(meant: entity, stage: nil, at: nil).flatMap { key in
                guard line[branch]?.contains(key) == true else {
                    return [(reading: PersonalPoint, holding: TimeConstraint)]()
                }
                
                let holding = TimeConstraint(map.holding(key, in: branch, from: node, to: node))
                
                return read.personal(at: node, in: key).map { (reading: $0, holding: holding) }
            }
        }
    }
    
    /// Whether a history of the branch read in may give an instant of coming to know it through no recorded way: not
    /// for an event that does not hold there.
    private func hasInstant(_ knowledge: Knowledge) -> Bool {
        guard case let .event(event) = knowledge else { return true }
        
        return map.branches(of: event).contains(map.branch)
    }
    
    /// Where a `learns` effect at `id` is of what is known, and where it is not; `nil` where it never is. A `learns`
    /// with `ends` that a `did` of the known event is a stop of knowing the event too.
    private func picking(
        _ learning: Learning,
        of knowledge: Knowledge,
        at id: String,
        ends: Bool
    ) -> (given: DefinitionalForm, absent: DefinitionalForm)? {
        let picked = (given: DefinitionalForm(.always), absent: DefinitionalForm(.never))
        switch (learning, knowledge) {
        case let (.event(learned), .event(known)):
            return learned == known ? picked : nil
            
        case let (.proposition(learned), .proposition(known)):
            return learned == known ? picked : nil
            
        case let (.proposition(.did(_, _, learned, _)), .event(known)):
            return ends && learned == known ? picked : nil
            
        case let (.selected(selector), .event(known)):
            return selection(selector, picks: known, at: id)
            
        default:
            return nil
        }
    }
    
    /// Where the selector of a `learns` effect at `id` picks the event, and where it does not, each field's given side
    /// joined with `and` and its absent side with `or`: among the events that start no later than the effect's event
    /// ends, `entity` and, where the records decide it, `place` (`EventPicker`), each whose start `during` allows, and,
    /// past a mover, each with a place reference whose `located` in `place` holds.
    private func selection(
        _ selector: EventSelector,
        picks known: String,
        at id: String
    ) -> (given: DefinitionalForm, absent: DefinitionalForm)? {
        guard
            let event = records[known],
            let pick = EventPicker(selector: selector, containment: containment).pick(event, id: known)
        else {
            return nil
        }
        
        let start = table.node(.event(known, .start))
        let end = table.node(.event(id, .end))
        var holding = [TimeAtom.difference(from: end, to: start, most: Bound(0))]
        var failing = [[TimeAtom.difference(from: start, to: end, most: Bound(0, isStrict: true))]]
        if let time = pick.during {
            let windows = reader.windows(of: time, for: start)
            holding += windows.flatMap { $0.membership(of: start) }
            failing += windows.flatMap { $0.complement(of: start) }
        }
        var given = DefinitionalForm(TimeConstraint(holding))
        var absent = DefinitionalForm(TimeConstraint(alternatives: failing))
        if let place = pick.place {
            let lying = pick.movers.map { reference in
                located(reference, in: place, isNegated: false)
            }
            given = given.and(lying.reduce(DefinitionalForm(.never)) { $0.or($1) })
            absent = absent.or(pick.movers.reduce(DefinitionalForm(.always)) { absent, reference in
                absent.and(located(reference, in: place, isNegated: true))
            })
        }
        
        return (given, absent)
    }
    
    /// Where the place reference lies in `place` at an instant it holds, or, negated, at none, with the definitions of
    /// the nodes the reading makes.
    private func located(_ reference: PlaceReference, in place: String, isNegated: Bool) -> DefinitionalForm {
        DefinitionalForm(conjunction: whereabouts.constraints(
            of: reference.place,
            stage: nil,
            place: place,
            at: reference.span,
            isNegated: isNegated
        ))
    }
}
