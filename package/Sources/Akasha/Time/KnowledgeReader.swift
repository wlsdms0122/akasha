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
    /// The events with a `learns` or a `believes` effect or a `uses` entry, which alone tell of knowing or believing
    /// beside the one known.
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
    private let order: TellingOrder
    /// Where a proposition holds in a branch, asked of what an instant of another branch than the one read in gives.
    private var holding: (Proposition, String?) -> DefinitionalForm = { _, _ in DefinitionalForm(.unknown) }
    
    // MARK: - Initializer
    init(
        canon: Canon,
        stageReader: StageTimeReader,
        map: StageMap,
        choices: ChoiceTable,
        table: PointTable,
        reader: TimeFormReader,
        whereabouts: WhereaboutsReader,
        containment: PlaceContainment,
        order: TellingOrder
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
        self.events = events.filter { _, event in
            event.uses?.isEmpty == false || event.effects?.contains(where: \.isAttitude) == true
        }
        self.records = Dictionary(events.map { ($0.id, $0.event) }) { first, _ in first }
        self.written = written
        self.stageReader = stageReader
        self.map = map
        self.choices = choices
        self.table = table
        self.reader = reader
        self.whereabouts = whereabouts
        self.containment = containment
        self.order = order
    }
    
    // MARK: - Public
    /// The same reader, asking `holding` where a proposition holds in another branch.
    func reading(by holding: @escaping (Proposition, String?) -> DefinitionalForm) -> KnowledgeReader {
        var reader = self
        reader.holding = holding
        
        return reader
    }
    
    /// Each source a `learns` effect of the event gives puts its point, the event's end, no earlier than the start of
    /// each event it names, but one with `way`, an explained learning, one with `from`, which is held through the
    /// teller, and one of a selector, which picks no later event. Each `tells` or `uses` way of the event is held to
    /// the coming to know it rests on (`resting`), a selector's for each event it picks, with the definitions its
    /// points read.
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        typealias Way = (entity: String, stage: String?, field: JSONPointer, knowledge: Knowledge, rank: TellingRank?)
        let end = table.node(.event(id, .end))
        var known: [String] = []
        var ways: [Way] = []
        var selecting: [(way: Way, absent: DefinitionalForm)] = []
        for (index, effect) in (event.effects ?? []).enumerated() {
            guard case let .learns(_, _, learning, from, way, false, _) = effect, from != nil || way == nil else {
                continue
            }
            
            let knowledge: Knowledge
            switch learning {
            case let .event(learned):
                knowledge = .event(learned)
                
            case let .proposition(proposition):
                knowledge = .proposition(proposition)
                
            case let .selected(selector):
                guard let from, mayLeave(from.entity) else { continue }
                
                let field = JSONPointer().appending("effects").appending(index).appending("from")
                for picked in records.keys.sorted() where map.branches(of: picked).contains(map.branch) {
                    guard let absent = selection(selector, picks: picked, at: id, ends: false)?.absent else { continue }
                    
                    let way = (from.entity, from.stage, field, Knowledge.event(picked), TellingRank?.none)
                    selecting.append((way: way, absent: absent))
                }
                continue
            }
            guard let from else {
                known += named(by: knowledge)
                continue
            }
            
            let field = JSONPointer().appending("effects").appending(index).appending("from")
            ways.append((from.entity, from.stage, field, knowledge, order.rank(of: id, effect: index, in: map.branch)))
        }
        for (index, use) in (event.uses ?? []).enumerated() {
            let field = JSONPointer().appending("uses").appending(index)
            ways.append((use.entity, use.stage, field, use.knowledge, nil))
        }
        
        let bounds = known.map { learned in
            TimeConstraint([.difference(from: end, to: table.node(.event(learned, .start)), most: Bound(0))])
        }
        
        var definitions: [TimeConstraint] = []
        func rested(_ way: Way) -> TimeConstraint {
            instants(ofWayIn: id, of: way.knowledge).reduce(.never) { result, instant in
                let reference = EventReference(
                    entity: way.entity,
                    stage: way.stage,
                    event: id,
                    field: way.field,
                    at: instant.node
                )
                let lines = stageReader.lines(of: reference, at: instant.node)
                let resting = resting(
                    of: way.knowledge,
                    by: way.entity,
                    lines: lines,
                    telling: way.rank,
                    definitions: &definitions
                )
                
                return result.or(instant.given.and(resting))
            }
        }
        let rested = ways.map(rested) + selecting.map { way, absent in
            definitions += absent.definitions
            
            return absent.constraint.or(rested(way))
        }
        
        // The nodes of an order stand for no choice of a history: each is one the network defines.
        let ordered = ways.compactMap(\.rank).map { rank in
            TimeConstraint(
                formula: .atom(.difference(from: rank.node, to: 0, most: Bound(0))),
                defined: [rank.node] + (rank.support.map { [$0.instant, $0.rank] } ?? [])
            )
        }
        
        return bounds + rested + ordered + definitions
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
            
            let failed = failing(of: entity, stage: stage, at: moment, over: window, except: except, truth: truth) {
                stretches(of: knowledge, by: $0, line: $1, definitions: &definitions)
            } fluent: { [self] entity, point, line in
                var definitions: [TimeConstraint] = []
                let read = knowing(
                    knowledge,
                    by: entity,
                    reading: point,
                    line: line,
                    isNegated: true,
                    definitions: &definitions
                )
                
                return definitions.reduce(read) { read, definition in read.map { $0.and(definition) } }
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
            
            return failing(of: entity, stage: stage, at: moment, over: window, except: except, truth: nil) {
                stretches(
                    points: points(believing: proposition, by: $0, on: $1),
                    instants: choices.instants(believing: proposition, by: $0),
                    named: [],
                    by: $0,
                    line: $1
                )
            } fluent: {
                fluent(
                    points: points(believing: proposition, by: $0, on: $2),
                    instants: choices.instants(believing: proposition, by: $0),
                    named: [],
                    by: $0,
                    reading: $1,
                    line: $2,
                    isNegated: true
                )
            }
        }
        
        return read(of: entity, stage: stage, at: moment, except: except, truth: nil, isNegated: isNegated) {
            fluent(
                points: points(believing: proposition, by: $0, on: $2),
                instants: choices.instants(believing: proposition, by: $0),
                named: [],
                by: $0,
                reading: $1,
                line: $2,
                isNegated: isNegated
            )
        }
    }
    
    /// Where a history gives `instant` as one at which the entity came to know what is known through no recorded way
    /// (`coming(of:instant:named:points:)`). `truth` is where the known proposition holds, as none gives one where it
    /// fails, and `nil` for an event. With the definitions its points read.
    func coming(
        to knowledge: Knowledge,
        by entity: String,
        at instant: UnrecordedInstant,
        truth: TimeConstraint?
    ) -> TimeConstraint {
        guard hasInstant(knowledge, in: map.branch) else { return .never }
        
        let named: [String]
        switch knowledge {
        case let .event(event):
            named = [event]
            
        case let .proposition(proposition):
            named = self.named(by: proposition)
        }
        var definitions: [TimeConstraint] = []
        let came = coming(of: entity, instant: instant, named: named) {
            points(of: knowledge, by: entity, on: $0, definitions: &definitions)
        }
        
        return definitions.reduce(truth?.and(came) ?? came) { $0.and($1) }
    }
    
    /// Where a history gives `instant` as one at which the entity came to believe the proposition through no recorded
    /// way.
    func coming(
        believing proposition: Proposition,
        by entity: String,
        at instant: UnrecordedInstant
    ) -> TimeConstraint {
        coming(of: entity, instant: instant, named: []) {
            points(believing: proposition, by: entity, on: $0)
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
            points(believing: proposition, by: entity, on: line).compactMap(\.change)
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
    
    /// The cases in which a stop in the event `stop` is the first change to give up the claim of the `believes` effect
    /// at `index` of the event: one set of constraints for each stage the effect's reference may mean and each reading
    /// of such a stop, all of which hold in such a placement, the order of the two first; `.unknown` alone where it is
    /// not read.
    func endings(
        of event: String,
        effect index: Int,
        by entity: String,
        stage: String?,
        believing claim: Proposition,
        in stop: String
    ) -> [[TimeConstraint]] {
        let end = table.node(.event(event, .end))
        let reference = EventReference(entity: entity, stage: stage, effect: index, in: event, table: table)
        var cases: [[TimeConstraint]] = []
        for (start, line) in stageReader.lines(of: reference, at: end) {
            guard let line else { return [[.unknown]] }
            
            let points = points(believing: claim, by: entity, on: line.whole)
            for (index, point) in points.enumerated() where point.kind == .stop && point.source?.id == stop {
                cases += point.readings.map { ending(at: $0, of: index, from: start, among: points) }
            }
        }
        
        return cases.filter { !$0.contains(where: \.isNever) }
    }
    
    /// Whether the `tells` or `uses` way at `field` of the event is there in some history and no one source of the
    /// entity knowing `knowledge`, or, for a `did`, its event, gives a knowing that goes on to it in every history it
    /// is there in; `true` where that is not read. A way of `selector` is there where the selector picks the event.
    /// `isLeft` is whether some history may meet constraints.
    func needsSource(
        _ knowledge: Knowledge,
        by entity: String,
        stage: String?,
        at event: String,
        field: JSONPointer,
        selector: EventSelector?,
        isLeft: ([TimeConstraint]) -> Bool
    ) -> Bool {
        var given = DefinitionalForm(.always)
        if let selector {
            guard
                case let .event(known) = knowledge,
                let picked = picking(.selected(selector), of: knowledge, at: event, ends: false),
                map.branches(of: known).contains(map.branch)
            else {
                return false
            }
            
            given = picked.given
        }
        var known = [knowledge]
        if case let .proposition(proposition) = knowledge, let event = proposition.happened {
            known.append(.event(event))
        }
        
        let ways = instants(ofWayIn: event, of: knowledge).flatMap { instant in
            let reference = EventReference(entity: entity, stage: stage, event: event, field: field, at: instant.node)
            
            return stageReader.lines(of: reference, at: instant.node).map { (instant: instant, read: $0) }
        }
        var cases: [(way: PersonalPoint, there: [TimeConstraint], points: [[KnowingPoint]])] = []
        for (instant, (way, line)) in ways {
            guard let line else { return true }
            
            var definitions = given.definitions
            var points: [[KnowingPoint]] = []
            for knowledge in known {
                guard
                    let read = self.points(of: knowledge, by: entity, on: line, definitions: &definitions)
                else {
                    return true
                }
                
                points.append(read)
            }
            let there = [TimeConstraint(formula: way.condition), instant.given, given.constraint]
                .filter { !$0.isAlways }
            cases.append((way: way, there: there + definitions, points: points))
        }
        
        var isGiven = false
        for index in known.indices {
            var sources: [RecordValue] = []
            for source in cases.flatMap({ $0.points[index] }).filter({ $0.kind == .start }).compactMap(\.source)
            where !sources.contains(source) {
                sources.append(source)
            }
            for source in sources {
                isGiven = true
                let isEnding = cases.contains { way, there, points in
                    let hasLapse = points[index].contains { $0.lapse != nil }
                    
                    // The stops alone, fewer to search than with the lapses, end most that end.
                    return (hasLapse ? [false, true] : [false]).contains { isLapsing in
                        isLeft(there + ending(source, before: way, among: points[index], isLapsing: isLapsing))
                    }
                }
                guard isEnding else { return false }
            }
        }
        
        return isGiven || cases.isEmpty || cases.contains { isLeft($0.there) }
    }
    
    // MARK: - Private
    private func named(by knowledge: Knowledge) -> [String] {
        switch knowledge {
        case let .event(event):
            return [event]
            
        case let .proposition(proposition):
            return named(by: proposition)
        }
    }
    
    /// The instants at which a `tells` or `uses` way of the event `id` may lie, each where it lies there, `given`, and
    /// where it does not, `absent`: the latest start of an event the known names that starts inside `id`, after its
    /// start and no later than its end, and where none does, the start of `id`.
    private func instants(
        ofWayIn id: String,
        of knowledge: Knowledge
    ) -> [(node: Int, given: TimeConstraint, absent: TimeConstraint)] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        let starts = named(by: knowledge).filter { $0 != id }.map { table.node(.event($0, .start)) }
        func isInside(_ node: Int) -> TimeConstraint {
            TimeConstraint([
                .difference(from: node, to: start, most: Bound(0, isStrict: true)),
                .difference(from: end, to: node, most: Bound(0))
            ])
        }
        func isOutside(_ node: Int) -> TimeConstraint {
            TimeConstraint(alternatives: [
                [.difference(from: start, to: node, most: Bound(0))],
                [.difference(from: node, to: end, most: Bound(0, isStrict: true))]
            ])
        }
        func isBefore(_ first: Int, _ second: Int, isStrict: Bool) -> TimeConstraint {
            TimeConstraint([.difference(from: second, to: first, most: Bound(0, isStrict: isStrict))])
        }
        
        let own = (
            node: start,
            given: starts.reduce(TimeConstraint.always) { $0.and(isOutside($1)) },
            absent: starts.reduce(TimeConstraint.never) { $0.or(isInside($1)) }
        )
        
        return [own] + starts.enumerated().map { index, node in
            // Of two that start together the first counts.
            let others = starts.enumerated().filter { $0.offset != index }
            let given = others.reduce(isInside(node)) { given, other in
                given.and(isOutside(other.element).or(isBefore(other.element, node, isStrict: other.offset < index)))
            }
            let absent = others.reduce(isOutside(node)) { absent, other in
                absent.or(isInside(other.element).and(isBefore(node, other.element, isStrict: other.offset > index)))
            }
            
            return (node: node, given: given, absent: absent)
        }
    }
    
    /// Whether the entity has a stage in the branch that starts or stops there.
    private func mayLeave(_ entity: String) -> Bool {
        map.readings(of: entity).contains { key in
            map.frames[key].map { $0.start != nil || $0.stop != nil } ?? false
        }
    }
    
    /// Where no knowing that `source` starts goes on to `way`, `points` being the changes on the line: at each of its
    /// readings it is absent, lies after the way, or a stop, or, where `isLapsing`, a lapse that happens, lies at or
    /// after it and at or before the way. The lapse of a start before the source does not happen from there on, and
    /// that of another, where no stop lies there, does unless a start lies after its own and at or before it.
    private func ending(
        _ source: RecordValue,
        before way: PersonalPoint,
        among points: [KnowingPoint],
        isLapsing: Bool
    ) -> [TimeConstraint] {
        points.filter { $0.kind == .start && $0.source == source }.map { start in
            start.absent.or(some(of: start) { reading in
                var ended = compare(way, reading, isStrict: true)
                for point in points where point.kind == .stop {
                    ended = ended.or(point.given.and(some(of: point) { stop in
                        compare(reading, stop, isStrict: false).and(compare(stop, way, isStrict: false))
                    }))
                }
                for (index, point) in points.enumerated() where isLapsing && point.lapse != nil {
                    ended = ended.or(point.given.and(some(of: point) { lapsing in
                        guard let lapse = point.lapse(at: lapsing) else { return .never }
                        
                        var happening = compare(reading, lapsing, isStrict: false)
                            .and(compare(lapse, way, isStrict: false))
                        for (other, renewal) in points.enumerated() where renewal.kind == .start && other != index {
                            happening = happening.and(renewal.absent.or(some(of: renewal) { renewed in
                                compare(renewed, lapsing, isStrict: false).or(compare(lapse, renewed, isStrict: true))
                            }))
                        }
                        
                        return happening
                    }))
                }
                
                return ended
            })
        }
    }
    
    /// Where the stop at `index` of `points`, read as `stop`, is the first to give up a claim held from `start`: no
    /// earlier than it, no other stop at or after `start` and before it, and no lapse that happens there. The lapse of
    /// a start before `start` does not happen from there on, and that of a later one, where no stop lies before
    /// `stop`, does unless another start lies after it and at or before the lapse.
    private func ending(
        at stop: PersonalPoint,
        of index: Int,
        from start: PersonalPoint,
        among points: [KnowingPoint]
    ) -> [TimeConstraint] {
        var constraints = [compare(start, stop, isStrict: false)]
        for (other, point) in points.enumerated() where other != index {
            switch point.kind {
            case .stop:
                constraints.append(point.absent.or(some(of: point) { reading in
                    compare(reading, start, isStrict: true).or(compare(stop, reading, isStrict: false))
                }))
                
            case .start where point.lapse != nil:
                constraints.append(point.absent.or(some(of: point) { reading in
                    guard let lapse = point.lapse(at: reading) else { return .always }
                    
                    var outside = compare(reading, start, isStrict: true).or(compare(stop, lapse, isStrict: false))
                    for (another, renewal) in points.enumerated() where renewal.kind == .start && another != other {
                        outside = outside.or(some(of: renewal) { renewed in
                            compare(reading, renewed, isStrict: true).and(compare(renewed, lapse, isStrict: false))
                        })
                    }
                    
                    return outside
                }))
                
            case .start, .way:
                continue
            }
        }
        
        return constraints
    }
    
    /// The lapse of the start at `index` of the event among the changes `points` gives on a line, in each stage the
    /// reference may mean there; the start counts where its `given` holds. `.unknown` where it is not read.
    private func lapse(
        of event: String,
        effect index: Int,
        by entity: String,
        stage: String?,
        points: (StageLine) -> [KnowingPoint]?
    ) -> (happens: [TimeConstraint], fails: [TimeConstraint]) {
        let unknown = (happens: [TimeConstraint.unknown], fails: [TimeConstraint.unknown])
        let node = table.node(.lapse(event, effect: index))
        let end = table.node(.event(event, .end))
        let reference = EventReference(
            entity: entity,
            stage: stage,
            effect: index,
            in: event,
            table: table,
            hasLapse: true
        )
        var reads: [(happens: [TimeConstraint], fails: TimeConstraint)] = []
        for (reading, line) in stageReader.lines(of: reference, at: end) {
            guard let line, let found = points(line.whole) else { return unknown }
            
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
        fluent: (String, PersonalPoint, StageLine) -> TimeConstraint?
    ) -> [TimeConstraint] {
        guard let point = stageReader.point(of: moment, isNegated: isNegated) else { return [.unknown] }
        guard let entity else {
            return some(at: point, except: except, truth: truth, isNegated: isNegated, fluent: fluent)
        }
        
        return read(of: entity, stage: stage, at: point, truth: truth, isNegated: isNegated, fluent: fluent)
            .map { [$0] } ?? []
    }
    
    /// The fluent of `entity` at the instant `point`, in the stage its reference reads there, or out of world time;
    /// `nil` where it holds in every history, whatever the pick. `.unknown` where it is not read.
    private func read(
        of entity: String,
        stage: String?,
        at point: StagePoint,
        truth: TimeConstraint?,
        isNegated: Bool,
        fluent: (String, PersonalPoint, StageLine) -> TimeConstraint?
    ) -> TimeConstraint? {
        let (lines, agreement) = stageReader.lines(of: entity, stage: stage, at: point.node)
        // An entity with no stage in the branch knows and believes nothing there.
        var value = lines.isEmpty && isNegated ? TimeConstraint.always : .never
        for (reading, line) in lines {
            guard let line, let read = fluent(entity, reading, line) else { return .unknown }
            
            value = value.or(TimeConstraint(formula: reading.condition).and(read))
        }
        var result = truth.map { isNegated ? $0.or(value) : $0.and(value) } ?? value
        guard !result.isAlways else { return nil }
        
        if let stage {
            let holding = TimeConstraint(map.holding(
                StageKey(entity: entity, start: stage),
                from: point.node,
                to: point.node
            ))
            result = isNegated ? holding.negation().or(result) : holding.and(result)
        }
        
        return TimeConstraint(point.atoms).and(result).and(agreement)
    }
    
    /// Some entity but those of `except` holds the fluent read in a stage of it that holds the point: one alternative
    /// for each stage of each entity. Negated, none does: one constraint for each stage, that it does not hold the
    /// point, the fluent fails in it or `truth` holds. A stage not read is `.unknown` there.
    private func some(
        at point: StagePoint,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool,
        fluent: (String, PersonalPoint, StageLine) -> TimeConstraint?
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
                            guard let value, let read = fluent(entity, personal, line) else { return nil }
                            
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
    
    /// Where a fluent fails at every instant of a window, for `entity`, in the stage the reference reads at each, in
    /// world time or out of it (`StageTimeReader.failing`), or, where it is `nil`, for every entity but those of
    /// `except`, in every stage. `holding` gives the personal times it holds at on the line of a stage, `nil` where it
    /// is not read, and `fluent` where it fails at one point. `truth`, where the known proposition fails, is disjoined
    /// to each constraint. An entity or stage not read is `.unknown` there.
    private func failing(
        of entity: String?,
        stage: String?,
        at moment: Moment,
        over window: StageWindow,
        except: [String],
        truth: TimeConstraint?,
        holding: (String, StageLine) -> [PersonalStretch]?,
        fluent: @escaping (String, PersonalPoint, StageLine) -> TimeConstraint?
    ) -> [TimeConstraint] {
        func held(_ key: StageKey) -> [(line: StageLine, held: [PersonalStretch])]? {
            let lines = map.lines(of: key) ?? []
            let read = lines.compactMap { line in holding(key.entity, line).map { (line: line, held: $0) } }
            
            return read.count == lines.count ? read : nil
        }
        var forms: [DefinitionalForm] = []
        if let entity {
            forms = stageReader.failing(
                of: entity,
                stage: stage,
                at: moment,
                over: window,
                isReadOutside: true,
                holding: held
            ) { node in
                let point = StagePoint(node: node, atoms: [])
                let failed = read(of: entity, stage: stage, at: point, truth: truth, isNegated: true, fluent: fluent)
                
                return DefinitionalForm(failed ?? .always)
            }
        } else {
            for other in entities where !except.contains(other) {
                for key in map.stages(meant: other, stage: nil, at: nil) {
                    guard let frame = map.frames[key] else { continue }
                    
                    forms += stageReader.missed(window.within(frame), in: key, holding: held(key))
                }
            }
        }
        var constraints = [TimeConstraint(window.definitions)]
        for form in forms {
            let failed = truth.map { DefinitionalForm($0).or(form) } ?? form
            constraints += (failed.constraint.isAlways ? [] : [failed.constraint]) + failed.definitions
        }
        
        return constraints
    }
    
    /// The personal times at which the entity knows, read on `line`; `nil` where it is not read. Knowing that a `did`
    /// of an event holds where the entity knows the event, too.
    private func stretches(
        of knowledge: Knowledge,
        by entity: String,
        line: StageLine,
        definitions: inout [TimeConstraint]
    ) -> [PersonalStretch]? {
        func reading(_ knowledge: Knowledge, named: [String]) -> [PersonalStretch]? {
            stretches(
                points: points(of: knowledge, by: entity, on: line, definitions: &definitions),
                instants: choices.instants(of: knowledge, by: entity),
                named: named,
                given: { given(knowledge, in: $0.branch, definitions: &definitions) },
                by: entity,
                line: line
            )
        }
        switch knowledge {
        case let .event(event):
            return reading(knowledge, named: [event])
            
        case let .proposition(proposition):
            guard let own = reading(knowledge, named: named(by: proposition)) else { return nil }
            guard let event = proposition.happened else { return own }
            
            return reading(.event(event), named: [event]).map { own + $0 }
        }
    }
    
    /// The personal times at which the entity knows or believes, read on `line`: from each start given to the first
    /// stop or lapse given at or after it; and, before the first change, from each instant of coming to know or
    /// believe, which there is not where it lies in no reading of the line or before the start of an event of `named`.
    /// A point with more than one reading has the one whose condition holds. `nil` where the points are not read.
    private func stretches(
        points: [KnowingPoint]?,
        instants comings: [UnrecordedInstant],
        named: [String],
        given: (UnrecordedInstant) -> TimeConstraint = { _ in .always },
        by entity: String,
        line: StageLine
    ) -> [PersonalStretch]? {
        guard let points else { return nil }
        
        func point(_ change: KnowingPoint) -> PersonalStretch.Point {
            (readings: change.readings, absent: change.absent)
        }
        func ends(_ kinds: [KnowingKind]) -> [PersonalStretch.End] {
            points.filter { kinds.contains($0.kind) }.map { .change(point($0), given: $0.given) }
        }
        let stops = ends([.stop])
        let stretches = points.enumerated().filter { $0.element.kind == .start }.map { index, start in
            // A lapse of an earlier start never ends it, as each start pre-empts the lapses of those before it.
            let lapses = points.enumerated().compactMap { other, change -> PersonalStretch.End? in
                guard change.lapse != nil else { return nil }
                
                let lapse = (readings: change.readings.map { change.lapse(at: $0) }, absent: change.absent)
                
                return other == index ? .own(lapse) : .lapse(lapse, from: point(change), given: change.given)
            }
            
            return PersonalStretch(start: point(start), ends: stops + lapses)
        }
        
        // An instant is taken to be given where the known fails in its branch too, as a history without it is one more.
        let allowed = comings.filter { !given($0).isNever }
        
        return stretches + self.comings(allowed, of: entity, on: line).map { coming, instants in
            let absent = choices.truth(of: coming.truth, isNegated: true)
                .or(instants.absent)
                .or(bounds(of: coming, named: named).negation())
            
            return PersonalStretch(
                start: (readings: instants.readings, absent: absent),
                ends: ends([.start, .stop]),
                isEndedEarlier: true
            )
        }
    }
    
    /// Where a `tells` or `uses` way at one of `lines` rests on a coming to know, one that tells in `telling` through
    /// its support where it has one (`KnowingSupport`).
    private func resting(
        of knowledge: Knowledge,
        by entity: String,
        lines: [(point: PersonalPoint, line: StageLine?)],
        telling: TellingRank?,
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint {
        guard let telling, let support = telling.support, !lines.isEmpty else {
            return resting(of: knowledge, by: entity, lines: lines, rank: telling?.node, definitions: &definitions)
        }
        
        let instants = map.personal(at: support.instant, in: support.stage)
        let supported = resting(
            of: knowledge,
            by: entity,
            lines: instants.map { (point: $0, line: map.lines(of: support.stage)?.first) },
            rank: support.rank,
            definitions: &definitions
        )
        let isAfter = lines.reduce(TimeConstraint.never) { result, line in
            instants.reduce(result) { $0.or(compare($1, line.point, isStrict: false)) }
        }
        
        return isAfter.and(isBefore(support.rank, telling.node)).and(supported)
    }
    
    /// Where a `tells` or `uses` way at one of `lines` rests on a coming to know: a start or stop of the entity knowing
    /// it is given on the way's line at or before the way, or an unrecorded instant lies in a reading of the line that
    /// holds it, at or before the way and not before the start of any event the known names. Knowing a `did` rests on
    /// coming to know it or its event, as knowing an event is knowing each `did` of it that is true, and the way
    /// asserts this one. `rank` is that of the telling a `tells` way tells in, or of its shared support.
    private func resting(
        of knowledge: Knowledge,
        by entity: String,
        lines: [(point: PersonalPoint, line: StageLine?)],
        rank: Int?,
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint {
        switch knowledge {
        case let .event(event):
            return resting(
                of: knowledge,
                named: [event],
                by: entity,
                lines: lines,
                rank: rank,
                definitions: &definitions
            )
            
        case let .proposition(proposition):
            let names = named(by: proposition)
            let own = resting(
                of: knowledge,
                named: names,
                by: entity,
                lines: lines,
                rank: rank,
                definitions: &definitions
            )
            guard let event = proposition.happened else { return own }
            
            // Tellings of the event rest on none of the proposition, so the two leave no ring between them.
            let known = resting(
                of: .event(event),
                named: [event],
                by: entity,
                lines: lines,
                rank: nil,
                definitions: &definitions
            )
            
            return own.or(known)
        }
    }
    
    /// Where the way rests on coming to know `knowledge`, not before the start of any event in `named`: never for an
    /// entity with no stage in the branch, `unknown` where it is not read. A telling of `rank` rests on being told only
    /// by an earlier telling or by one that ends at or after each such start (`earlier`). The instant counts after the
    /// first change, too, where it changes no knowing, as coming to know again may go unrecorded.
    private func resting(
        of knowledge: Knowledge,
        named: [String],
        by entity: String,
        lines: [(point: PersonalPoint, line: StageLine?)],
        rank: Int?,
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint {
        let comings = choices.instants(of: knowledge, by: entity)
        var result = TimeConstraint.never
        for (way, line) in lines {
            guard
                let line,
                let points = points(of: knowledge, by: entity, on: line, definitions: &definitions)
            else {
                return .unknown
            }
            
            for change in points where change.kind != .way {
                let given = change.given.and(earlier(change, than: rank, named: named))
                for reading in change.readings {
                    result = result.or(given.and(compare(reading, way, isStrict: false)))
                }
            }
            for (coming, instants) in self.comings(comings, of: entity, on: line) {
                let given = choices.truth(of: coming.truth, isNegated: false)
                    .and(bounds(of: coming, named: named))
                    .and(given(knowledge, in: coming.branch, definitions: &definitions))
                for instant in instants.readings {
                    result = result.or(given.and(compare(instant, way, isStrict: false)))
                }
            }
        }
        
        return result
    }
    
    /// Where the change may be what a telling of `rank` rests on: where the telling that makes it is earlier, or ends
    /// no earlier than the start of each event in `named`; always, where either has no rank.
    private func earlier(_ change: KnowingPoint, than rank: Int?, named: [String]) -> TimeConstraint {
        guard let rank, let told = change.rank, let source = change.source else { return .always }
        
        let end = table.node(.event(source.id, .end))
        let isPast = TimeConstraint(named.map { event in
            .difference(from: end, to: table.node(.event(event, .start)), most: Bound(0))
        })
        
        return told == rank ? isPast : isPast.or(isBefore(told, rank))
    }
    
    private func isBefore(_ first: Int, _ second: Int) -> TimeConstraint {
        TimeConstraint([.difference(from: second, to: first, most: Bound(0, isStrict: true))])
    }
    
    /// Where the entity knows at `point`, read on `line`, or where it does not when negated; `nil` where it is not
    /// read. Knowing that a `did` of an event holds where the entity knows the event, too.
    private func knowing(
        _ knowledge: Knowledge,
        by entity: String,
        reading point: PersonalPoint,
        line: StageLine,
        isNegated: Bool,
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint? {
        func reading(_ knowledge: Knowledge, named: [String]) -> TimeConstraint? {
            fluent(
                points: points(of: knowledge, by: entity, on: line, definitions: &definitions),
                instants: choices.instants(of: knowledge, by: entity),
                named: named,
                given: { given(knowledge, in: $0.branch, definitions: &definitions) },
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
            guard let event = proposition.happened else { return own }
            
            let known = reading(.event(event), named: [event])
            guard own != nil || known != nil else { return nil }
            
            let first = own ?? .unknown
            let second = known ?? .unknown
            
            return isNegated ? first.and(second) : first.or(second)
        }
    }
    
    /// Where the entity's knowing or believing holds at `point`, read on `line`, or where it fails when negated; `nil`
    /// where it is not read. `points` are its changes and ways, `nil` where they are not read, `comings` the nodes of
    /// its comings to know or believe before the first change, each where `given` lets a history give it, and
    /// `named` the events whose starts those instants are not before.
    private func fluent(
        points: [KnowingPoint]?,
        instants comings: [UnrecordedInstant],
        named: [String],
        given: (UnrecordedInstant) -> TimeConstraint = { _ in .always },
        by entity: String,
        reading point: PersonalPoint,
        line: StageLine,
        isNegated: Bool
    ) -> TimeConstraint? {
        guard let points else { return nil }
        
        let read = self.comings(comings, of: entity, on: line)
        guard !read.isEmpty, points.allSatisfy({ !$0.readings.isEmpty }) else { return nil }
        
        var initial = isNegated ? TimeConstraint.always : .never
        for (coming, instants) in read {
            let allowed = given(coming)
            guard !allowed.isNever else { continue }
            
            let exists = choices.truth(of: coming.truth, isNegated: isNegated)
            if isNegated {
                initial = initial.and(instants.readings.reduce(exists.or(instants.absent)) { result, instant in
                    result.or(compare(point, instant, isStrict: true))
                })
            } else {
                let given = exists.and(bounds(of: coming, named: named)).and(allowed)
                initial = instants.readings.reduce(initial) { result, instant in
                    result.or(given.and(compare(instant, point, isStrict: false)))
                }
            }
        }
        let unchanged = unchanged(at: point, points: points, isNegated: isNegated)
        let changed = changed(at: point, points: points, isNegated: isNegated)
        
        return changed.or(unchanged.and(initial))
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
        on line: StageLine,
        definitions: inout [TimeConstraint]
    ) -> [KnowingPoint]? {
        var points: [KnowingPoint] = []
        func note(
            _ kind: KnowingKind,
            _ reference: EventReference,
            at node: Int,
            on line: StageLine,
            given: DefinitionalForm = DefinitionalForm(.always),
            absent: DefinitionalForm = DefinitionalForm(.never),
            source: RecordValue? = nil,
            telling: (event: String, effect: Int)? = nil,
            lapse: (node: Int, lasts: RecordValue)? = nil
        ) {
            let counted = stageReader.readings(of: reference, at: node, on: line).filter { !$0.readings.isEmpty }
            for read in counted {
                points.append(KnowingPoint(
                    kind: kind,
                    readings: read.readings,
                    given: given.constraint,
                    absent: absent.constraint.or(read.absent),
                    source: source,
                    rank: telling.flatMap { order.rank(of: $0.event, effect: $0.effect, in: read.branch)?.node },
                    lapse: lapse
                ))
            }
            if !counted.isEmpty {
                definitions += given.definitions + absent.definitions
            }
        }
        if case let .event(known) = knowledge {
            guard let event = records[known] else { return nil }
            
            let end = table.node(.event(known, .end))
            for (index, participant) in (event.participants ?? []).enumerated()
            where participant.entity == entity && participant.knows {
                let reference = EventReference(participant, at: index, in: known, table: table)
                let source = source(known, field: "participants", index: index)
                note(.start, reference, at: reference.from, on: line, source: source)
            }
            if event.isPublic {
                for branch in map.branches(of: known) {
                    for key in map.reading(in: branch).stages(meant: entity, stage: nil, at: nil) {
                        guard let isRead = line.past[branch]?[key] else { continue }
                        
                        let readings = map.reading(in: branch).personal(at: end, in: key)
                        guard !readings.isEmpty else { continue }
                        
                        let holding = TimeConstraint(map.holding(key, in: branch, from: end, to: end))
                            .and(TimeConstraint(formula: isRead))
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
            let end = table.node(.event(id, .end))
            for (index, effect) in (event.effects ?? []).enumerated() {
                guard
                    case let .learns(learner, stage, learning, from, _, ends, lasts) = effect,
                    let picked = picking(learning, of: knowledge, at: id, ends: ends)
                else {
                    continue
                }
                
                var branches = line
                if case let (.selected, .event(known)) = (learning, knowledge) {
                    // A selector picks among the events that hold in the branch it is read in.
                    branches = line.read(in: map.branches(of: known))
                }
                let field = JSONPointer().appending("effects").appending(index)
                if learner == entity {
                    let kind: KnowingKind = ends ? .stop : .start
                    let reference = EventReference(
                        entity: entity,
                        stage: stage,
                        effect: index,
                        in: id,
                        table: table,
                        hasLapse: lasts != nil
                    )
                    let source = source(id, field: "effects", index: index)
                    note(
                        kind,
                        reference,
                        at: end,
                        on: branches,
                        given: picked.given,
                        absent: picked.absent,
                        source: source,
                        telling: (event: id, effect: index),
                        lapse: lapse(of: source, effect: index, lasts: lasts)
                    )
                }
                if let from, from.entity == entity {
                    for instant in instants(ofWayIn: id, of: knowledge) {
                        let reference = EventReference(
                            entity: entity,
                            stage: from.stage,
                            event: id,
                            field: field.appending("from"),
                            at: instant.node
                        )
                        note(
                            .way,
                            reference,
                            at: instant.node,
                            on: branches,
                            given: picked.given.and(DefinitionalForm(instant.given)),
                            absent: picked.absent.or(DefinitionalForm(instant.absent))
                        )
                    }
                }
            }
            for (index, use) in (event.uses ?? []).enumerated() {
                guard use.entity == entity, use.knowledge == knowledge else { continue }
                
                let field = JSONPointer().appending("uses").appending(index)
                for instant in instants(ofWayIn: id, of: knowledge) {
                    let reference = EventReference(
                        entity: entity,
                        stage: use.stage,
                        event: id,
                        field: field,
                        at: instant.node
                    )
                    note(
                        .way,
                        reference,
                        at: instant.node,
                        on: line,
                        given: DefinitionalForm(instant.given),
                        absent: DefinitionalForm(instant.absent)
                    )
                }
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
        on line: StageLine
    ) -> [KnowingPoint] {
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
                    effect: index,
                    in: id,
                    table: table,
                    hasLapse: lasts != nil
                )
                let source = source(id, field: "effects", index: index)
                for read in stageReader.readings(of: reference, at: end, on: line) where !read.readings.isEmpty {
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
    
    /// Each of `comings` that may lie on the line, as `instants(of:at:on:)` reads it there: one of a stage of its own
    /// in that stage and those after it alone, so that what one body comes to know as it starts is not known before.
    private func comings(
        _ comings: [UnrecordedInstant],
        of entity: String,
        on line: StageLine
    ) -> [(coming: UnrecordedInstant, instants: (readings: [PersonalPoint], absent: TimeConstraint))] {
        comings
            .map { (coming: $0, instants: instants(of: entity, at: $0, on: line)) }
            .filter { !$0.instants.readings.isEmpty }
    }
    
    /// Where the instant is not before the start of any event in `named`.
    private func bounds(of coming: UnrecordedInstant, named: [String]) -> TimeConstraint {
        TimeConstraint(named.map { event in
            .difference(from: coming.node, to: table.node(.event(event, .start)), most: Bound(0))
        })
    }
    
    /// The instant of coming to know or believe read in each reading of the line, where that reading is the one the
    /// history gives it in, among those the branch read in may read, and holds it; with where it is one off the line.
    private func instants(
        of entity: String,
        at coming: UnrecordedInstant,
        on line: StageLine
    ) -> (readings: [PersonalPoint], absent: TimeConstraint) {
        let map = map.reading(in: coming.branch)
        let candidates = map.readings(of: entity).filter { coming.key == nil || $0 == coming.key }
        var readings: [PersonalPoint] = []
        var absent: [TimeFormula] = []
        for (index, key) in candidates.enumerated() {
            let picked = candidates.count > 1
                ? ChoiceTable.value(coming.stage, at: index, of: candidates.count)
                : .always
            let holding = TimeConstraint(map.holding(key, in: map.branch, from: coming.node, to: coming.node))
            let given = picked.and(holding).formula
            guard let isRead = line.past[map.branch]?[key] else {
                absent.append(given)
                continue
            }
            
            absent.append(.all([given, isRead.negation()]))
            readings += map.personal(at: coming.node, in: key).map { $0.conjoined(.all([given, isRead])) }
        }
        
        return (readings: readings, absent: TimeConstraint(formula: .any(absent)))
    }
    
    /// Where there is an instant of coming to know or believe: in the stage its node names, which holds it, not before
    /// the start of any event in `named`, and before the first change `points` gives on the stage's line, in personal
    /// order. `.unknown` where the line or a change on it is not read.
    private func coming(
        of entity: String,
        instant coming: UnrecordedInstant,
        named: [String],
        points: (StageLine) -> [KnowingPoint]?
    ) -> TimeConstraint {
        var first = TimeConstraint.never
        for key in map.readings(of: entity) {
            guard let lines = map.lines(of: key) else { return .unknown }
            
            let own = StageLine(
                condition: .always,
                stages: [map.branch: [key]],
                past: [map.branch: [key: .always]]
            )
            let instants = instants(of: entity, at: coming, on: own).readings
            for line in lines {
                guard let changes = points(line) else { return .unknown }
                
                for instant in instants {
                    first = first.or(
                        TimeConstraint(formula: .all([line.condition, instant.condition]))
                            .and(unchanged(at: instant, points: changes, isNegated: false))
                    )
                }
            }
        }
        
        return choices.truth(of: coming.truth, isNegated: false).and(bounds(of: coming, named: named)).and(first)
    }
    
    /// Where a history may give an instant of coming to know it through no recorded way in `branch`: not for an event
    /// that does not hold there, nor for a proposition that does not. That one holds in the branch read in is asked
    /// where it is read.
    private func given(
        _ knowledge: Knowledge,
        in branch: String?,
        definitions: inout [TimeConstraint]
    ) -> TimeConstraint {
        guard hasInstant(knowledge, in: branch) else { return .never }
        guard case let .proposition(proposition) = knowledge, branch != map.branch else { return .always }
        
        let holds = holding(proposition, branch)
        definitions += holds.definitions
        
        return holds.constraint
    }
    
    /// Whether a history may give an instant of coming to know it through no recorded way in `branch`: not for an event
    /// that does not hold there.
    private func hasInstant(_ knowledge: Knowledge, in branch: String?) -> Bool {
        guard case let .event(event) = knowledge else { return true }
        
        return map.branches(of: event).contains(branch)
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
            
        case let (.proposition(learned), .event(known)):
            return ends && learned.happened == known ? picked : nil
            
        case let (.selected(selector), .event(known)):
            return selection(selector, picks: known, at: id, ends: ends)
            
        default:
            return nil
        }
    }
    
    /// Where the selector of a `learns` effect at `id` picks the event, and where it does not, each field's given side
    /// joined with `and` and its absent side with `or`: among the events that start no later than the effect's event
    /// ends, or among all where it `ends` a knowing, `entity` and, where the records decide it, `place`
    /// (`EventPicker`), each whose start `during` allows, and, past a mover, each with a place reference whose
    /// `located` in `place` holds.
    private func selection(
        _ selector: EventSelector,
        picks known: String,
        at id: String,
        ends: Bool
    ) -> (given: DefinitionalForm, absent: DefinitionalForm)? {
        guard
            let event = records[known],
            let pick = EventPicker(selector: selector, containment: containment).pick(event, id: known)
        else {
            return nil
        }
        
        let start = table.node(.event(known, .start))
        let end = table.node(.event(id, .end))
        var holding = ends ? [] : [TimeAtom.difference(from: end, to: start, most: Bound(0))]
        var failing = ends ? [] : [[TimeAtom.difference(from: start, to: end, most: Bound(0, isStrict: true))]]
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
