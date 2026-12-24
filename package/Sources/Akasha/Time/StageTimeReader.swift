//
//  StageTimeReader.swift
//  Akasha
//

/// Reads the time constraints of stages and personal time, the places an event names among the references. A reference
/// that may mean more than one stage is one alternative for each. A time `at` on its failing side is read over its
/// instants (`window(of:)`), and adds nothing where they have no window. An event's constraints hold in every branch
/// it holds in, a reference meaning one stage in all; a proposition is read in the map's branch.
struct StageTimeReader {
    // MARK: - Property
    private let map: StageMap
    private let table: PointTable
    private let reader: TimeFormReader
    private let containment: PlaceContainment
    private let stays: StayTable
    
    // MARK: - Initializer
    init(map: StageMap, table: PointTable, reader: TimeFormReader, containment: PlaceContainment, stays: StayTable) {
        self.map = map
        self.table = table
        self.reader = reader
        self.containment = containment
        self.stays = stays
    }
    
    // MARK: - Public
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var constraints: [TimeConstraint] = []
        if let place = event.place {
            constraints += placing(place, at: id, from: start, to: end)
        }
        for effect in event.effects ?? [] {
            if case let .location(entity, stage, place, _, _) = effect {
                constraints += placing(place, at: id, from: start, to: end)
                constraints += cycling(entity, at: place)
                if let constraint = held(entity, stage: stage, at: id, from: start, to: end) {
                    constraints.append(constraint)
                }
            }
            guard case let .exists(entity, change) = effect else { continue }
            
            switch change {
            case .firstStart:
                break
                
            case .stop:
                constraints.append(stopping(entity, at: id))
                
            case let .laterStart(from, lived):
                constraints += continuing(entity, at: id, from: from, lived: lived)
                let key = StageKey(entity: entity, start: id)
                let ordering = map.branches(of: id).flatMap { map.ordering(ofStartOf: key, in: $0) }
                if !ordering.isEmpty {
                    constraints.append(TimeConstraint(ordering))
                }
            }
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            let from = participant.from == nil ? start : table.node(.entry(id, index: index, .start))
            let to = participant.to == nil ? end : table.node(.entry(id, index: index, .end))
            if let stretch = map.stretch(at: id, entry: index) {
                constraints += stretching(stretch)
            } else if let constraint = held(participant.entity, stage: participant.stage, at: id, from: from, to: to) {
                constraints.append(constraint)
            }
            if let place = participant.place {
                constraints += placing(place, at: id, from: from, to: to)
            }
            if let place = participant.place ?? event.place {
                constraints += cycling(participant.entity, at: place)
            }
        }
        
        return constraints
    }
    
    /// The constraint a time proposition of stages makes, or its negation; `.unknown` where this stage cannot state
    /// it. `exists` at a point is read by `WhereaboutsReader.existing(_:stage:at:isNegated:)`, here only where it fails
    /// over a window.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        if isNegated, let failing = failing(proposition) {
            return failing
        }
        if case .exists = proposition {
            return [.unknown]
        }
        
        return [reading(proposition, isNegated: isNegated)]
    }
    
    /// The constraints that a place the event names exists where the places that contain it there do, in the branch
    /// of the map, past the first mover on its chain (`spans(of:id:)`). None where no mover lies on the chain, as
    /// `constraints(of:id:)` reads those places.
    func containing(_ event: Event, id: String) -> [TimeConstraint] {
        spans(of: event, id: id).flatMap { span -> [TimeConstraint] in
            guard case let .mover(mover) = containment.climb(from: span.place, to: nil) else { return [] }
            
            return existing(past: mover, sharing: [span.interval], missed: .never)
        }
    }
    
    /// `exists` at the point: some stage the reference may mean holds it, a stage of each place up the chain to the
    /// first mover holds it, and past that mover a stage of each place the mover's stays put it in holds it
    /// (`existing(past:at:missed:passed:)`). Negated: no stage holds it, or one does and a place that contains it
    /// there holds no stage at it.
    func existing(_ entity: String, stage: String?, at point: StagePoint, isNegated: Bool) -> [TimeConstraint] {
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        let guards = stages.map { TimeFormula.all(map.holding($0, from: point.node, to: point.node).map { .atom($0) }) }
        var result = picking(guards, bodies: guards.map { _ in [] }, point: point, isNegated: isNegated)
        for container in containers(of: entity) {
            let holding = held(container, at: point.node)
            result = isNegated ? result.or(holding.negation()) : result.and(holding)
        }
        guard case let .mover(mover) = containment.climb(from: entity, to: nil) else { return [result] }
        guard isNegated else {
            return [result] + existing(past: mover, at: point.node, missed: .never)
        }
        
        return [result.or(missing(past: mover, at: point.node))]
    }
    
    /// Whether the place has a stage in the map's branch and every one holds every instant, so it exists wherever it
    /// is. A place with no stage there holds no instant, as `StageCover` reads it.
    func isTimeless(_ place: String) -> Bool {
        let stages = map.stages(meant: place, stage: nil, at: nil)
        
        return !stages.isEmpty && stages.allSatisfy { key in
            map.frames[key].map { $0.start == nil && $0.stop == nil } ?? true
        }
    }
    
    /// Where the position the node `position` names lies at `node` somewhere no record names or at a place that exists
    /// there: out of the places each place that is not timeless contains with no mover between, or a stage of it holds
    /// `node`; and out of those of each mover, or past the mover each place that contains it there exists.
    func allowing(_ position: Int, at node: Int) -> TimeConstraint {
        var result = TimeConstraint.always
        for place in containment.places {
            var needed = isTimeless(place) ? [] : [held(place, at: node)]
            if containment.movers.contains(place) {
                needed += existing(past: place, at: node, missed: .never)
            }
            for run in needed.isEmpty ? [] : containment.fixedRuns(of: place) {
                let outside = ChoiceTable.position(position, in: run, isNegated: true)
                // The children exclude each other, so where a position is read again its clause is left one child
                // and settled rather than branched on twice.
                let inside = ChoiceTable.position(position, in: run, isNegated: false)
                result = result.and(outside.or(needed.reduce(inside) { $0.and(Self.exclusive($1)) }))
            }
        }
        
        return result
    }
    
    /// Where a stage of the place holds `node`.
    func held(_ place: String, at node: Int) -> TimeConstraint {
        TimeConstraint(alternatives: map.stages(meant: place, stage: nil, at: nil).map {
            map.holding($0, from: node, to: node)
        })
    }
    
    /// Where the stay is of the stage: the reference of its entry or effect means it. A lasting stay `within` gives is
    /// of its stage.
    func meaning(_ stay: Whereabout, of key: StageKey, isNegated: Bool) -> TimeConstraint {
        guard let reference = stay.reference else { return isNegated ? .never : .always }
        
        return meaning(key, by: reference, isHeld: true, isNegated: isNegated)
    }
    
    /// Where the reference means `stage`, or where it does not: where it may mean several, the one its pick names, of
    /// those that hold it, and none where none holds it, which `isHeld` rules out, as an entry's stage holds its
    /// presence. A constant where it can mean that stage alone, and where it can never mean it.
    func meaning(
        _ stage: StageKey,
        by reference: EventReference,
        isHeld: Bool,
        isNegated: Bool
    ) -> TimeConstraint {
        let stages = map.stages(meant: reference)
        guard stages.contains(stage) else { return isNegated ? .always : .never }
        
        let isHeld = isHeld || reference.stage != nil || map.fixesStage(of: reference.entity, at: reference.event)
        guard stages.count > 1 || !isHeld else { return isNegated ? .never : .always }
        
        let pick = map.pick(by: reference)
        guard isNegated else { return TimeConstraint(pick.picking(stage) + map.holding(stage, over: reference)) }
        
        let others = TimeConstraint(alternatives: stages.filter { $0 != stage }.map { other in
            pick.picking(other) + map.holding(other, over: reference)
        })
        guard !isHeld else { return others }
        
        return others.or(TimeConstraint(alternatives: stages.map { map.holding($0, over: reference) }).negation())
    }
    
    /// Where the pick of a reference read at the instant `node` names the stage, which holds it.
    func meaning(_ stage: StageKey, by pick: StagePick, at node: Int) -> [TimeAtom] {
        pick.picking(stage) + map.holding(stage, from: node, to: node)
    }
    
    /// Where the stop of `entity` in `event` is that of the stage `key` (`stopping(_:at:as:)`).
    func stopping(_ entity: String, at event: String, as key: StageKey) -> TimeConstraint {
        let read = stopParts(entity, at: event, as: key)
        
        return TimeConstraint(formula: .all(read.atoms.map { .atom($0) } + read.lags))
    }
    
    /// The personal times a proposition's reference to `entity` may read at `node`, each with the line of its reading
    /// (`StageMap`), `nil` where that is not known: in the stage `stage` names, or as `meanings(of:holding:at:in:)`
    /// gives where it may mean more than one, the pick at the instant agreeing where `agreement` holds.
    func lines(
        of entity: String,
        stage: String?,
        at node: Int
    ) -> (readings: [(point: PersonalPoint, line: [String?: Set<StageKey>]?)], agreement: TimeConstraint) {
        let (pick, agreement) = map.pick(of: entity, stage: stage, at: node)
        guard stage == nil, pick.stages.count > 1 else {
            return (readings: lines(of: pick.stages, at: node), agreement: agreement)
        }
        
        let meanings = meanings(of: pick, holding: { map.holding($0, from: node, to: node) }, at: node, in: map)
        
        return (readings: meanings.flatMap { lines(of: $0.key, reading: $0.point) }, agreement: agreement)
    }
    
    /// The personal times the reference may read at `node`, each with the line of its reading, as
    /// `readings(of:at:on:)` gives them before the line.
    func lines(
        of reference: EventReference,
        at node: Int
    ) -> [(point: PersonalPoint, line: [String?: Set<StageKey>]?)] {
        let stages = map.stages(meant: reference)
        guard isUnsettled(reference, among: stages, in: map) else { return lines(of: stages, at: node) }
        
        let pick = map.pick(by: reference)
        let meanings = meanings(
            of: pick,
            holding: { map.holding($0, over: reference) },
            at: node,
            in: map,
            hasLapse: reference.hasLapse
        )
        
        return meanings.flatMap { lines(of: $0.key, reading: $0.point) }
    }
    
    /// The personal times the reference may read at `node` on `line`, once for each branch its event holds in where a
    /// stage it may mean is on the line, as the change counts in each of those readings; with where it is absent from
    /// them: where the history picks among its stages, as `meanings(of:holding:at:in:)` gives in that branch, absent
    /// where the pick is off the line there. `nil` where it means no stage.
    func readings(
        of reference: EventReference,
        at node: Int,
        on line: [String?: Set<StageKey>]
    ) -> [(readings: [PersonalPoint], absent: TimeConstraint)]? {
        let stages = map.stages(meant: reference)
        guard !stages.isEmpty else { return nil }
        
        let pick = map.pick(by: reference)
        let holding = { (key: StageKey) in map.holding(key, over: reference) }
        var reads: [(readings: [PersonalPoint], absent: TimeConstraint)] = []
        for branch in map.branches(of: reference.event) {
            let keys = stages.filter { line[branch]?.contains($0) == true && map.frame(of: $0, in: branch) != nil }
            guard !keys.isEmpty else { continue }
            
            let reading = map.reading(in: branch)
            guard isUnsettled(reference, among: stages, in: reading) else {
                reads.append((readings: keys.flatMap { reading.personal(at: node, in: $0) }, absent: .never))
                continue
            }
            
            let meanings = meanings(
                of: pick,
                holding: holding,
                at: node,
                in: reading,
                hasLapse: reference.hasLapse
            )
            let readings = meanings.filter { keys.contains($0.key) }.map(\.point)
            let off = meanings.filter { !keys.contains($0.key) }.map(\.point.condition)
            reads.append((readings: readings, absent: TimeConstraint(formula: .any(off))))
        }
        
        return reads
    }
    
    /// A time `at` or a span is read at a node of its own placed in it, which holds where some instant of it does. Its
    /// negation, at every instant, is read over `window(of:)` instead, and not here.
    func point(of moment: Moment, isNegated: Bool) -> StagePoint? {
        switch moment {
        case let .anchor(anchor):
            return StagePoint(node: reader.node(of: anchor), atoms: [])
            
        case let .time(time):
            guard !isNegated else { return nil }
            
            let node = table.makeNode()
            let atoms = reader.windows(of: time, for: node).flatMap { $0.membership(of: node) }
            
            return StagePoint(node: node, atoms: atoms)
            
        case let .span(from, to):
            guard !isNegated else { return nil }
            
            let node = table.makeNode()
            
            return StagePoint(node: node, atoms: [
                .difference(from: node, to: table.node(from), most: Bound(0)),
                .difference(from: table.node(to), to: node, most: Bound(0))
            ])
        }
    }
    
    /// The instants a time `at` allows: each edge of each form bounds them, at a node of its own where it lies at an
    /// offset from its node, and each form that is a union of windows (`WindowUnion`) holds them; two or more such hold
    /// those they share, ranges as bounds (`TimeFormReader.bounds(of:)`), the rest over their common period
    /// (`TimeFormReader.intersection(of:)`). `nil` for an anchor, for unions not read together, and for any other form
    /// not one interval. A span's are those between its points.
    func window(of moment: Moment) -> StageWindow? {
        if case let .span(from, to) = moment {
            return StageWindow(
                definitions: [],
                lowers: [(node: table.node(from), isInclusive: true)],
                uppers: [(node: table.node(to), isInclusive: true)]
            )
        }
        guard case let .time(time) = moment else { return nil }
        
        let probe = table.makeNode()
        var definitions: [TimeAtom] = []
        var lowers: [(node: Int, isInclusive: Bool)] = []
        var uppers: [(node: Int, isInclusive: Bool)] = []
        var unions: [WindowUnion] = []
        var edges: [(edge: WindowEdge, isLower: Bool)] = []
        for form in time.forms {
            if let described = reader.union(of: form) {
                unions.append(described)
                definitions += described.definitions
                continue
            }
            let window = reader.window(of: form, for: probe)
            guard
                window.conditions.isEmpty,
                window.exclusions.isEmpty,
                !window.definitions.contains(where: { $0.mentions(probe) })
            else {
                return nil
            }
            
            definitions += window.definitions
            edges += [(window.lower, true), (window.upper, false)].compactMap { edge, isLower in
                edge.map { (edge: $0, isLower: isLower) }
            }
        }
        let holdsUnions = !unions.isEmpty
        if unions.count > 1 {
            for union in unions {
                guard let bounds = reader.bounds(of: union) else { continue }
                
                definitions += bounds.definitions
                edges += [(edge: bounds.lower, isLower: true), (edge: bounds.upper, isLower: false)]
            }
            guard let shared = reader.intersection(of: unions) else { return nil }
            
            unions = shared
        }
        for (edge, isLower) in edges {
            let placed = placing(edge)
            definitions += placed.atoms
            if isLower {
                lowers.append((node: placed.node, isInclusive: edge.isInclusive))
            } else {
                uppers.append((node: placed.node, isInclusive: edge.isInclusive))
            }
        }
        
        return StageWindow(
            definitions: definitions,
            lowers: lowers,
            uppers: uppers,
            unions: holdsUnions ? unions : nil
        )
    }
    
    /// Where a proposition of personal time whose reference names `entity` fails at every instant of the window of
    /// `moment`: in each stage the reference may mean where one alone may, and otherwise in the one a history means at
    /// each instant (`SharedStageReader`); and, where `isReadOutside`, out of world time (`outside(among:in:)`).
    /// `holding` gives the personal times it holds at in a stage on each line of its reading, `nil` where they are not
    /// read, and `failing` where it fails at the instant of a node.
    func failing(
        of entity: String,
        stage: String?,
        at moment: Moment,
        over window: StageWindow,
        isReadOutside: Bool,
        holding: (StageKey) -> [(line: StageLine, held: [PersonalStretch])]?,
        failing: @escaping (Int) -> DefinitionalForm
    ) -> [DefinitionalForm] {
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        let held = stages.map { (key: $0, lines: holding($0)) }
        let outside = !isReadOutside || stage != nil ? [] : outside(among: stages, in: window).flatMap { reading in
            let lines = held.first { $0.key == reading.key }?.lines
            
            return missed(reading.window, in: reading.key, holding: lines).map { $0.or(reading.otherwise) }
        }
        guard stage == nil, stages.count > 1 else {
            return outside + held.flatMap { key, lines in
                map.frames[key].map { missed(window.within($0), in: key, holding: lines) } ?? []
            }
        }
        
        var sets: [StageKey: InstantSet] = [:]
        var unplaced: [(key: StageKey, missed: (InstantSet) -> [DefinitionalForm])] = []
        var definitions: [TimeConstraint] = []
        for (key, lines) in held {
            guard let frame = map.frames[key] else { continue }
            guard let lines, !lines.isEmpty, frame.stretches.isEmpty else {
                unplaced.append((key: key, missed: { [self] set in
                    missed(window.within(frame).narrowed(into: set, from: frame.origin), in: key, holding: lines)
                }))
                continue
            }
            
            let placer = PersonalPointPlacer(origin: frame.origin, reader: reader, table: table)
            sets[key] = .cases(lines.map { line, stretches in
                (condition: line.condition, set: .any(stretches.map { $0.instants(placed: placer.placed) }))
            }, absent: .never)
            definitions += placer.definitions
        }
        let rule = WindowRule(
            truth: table.makeNode(),
            entities: [entity],
            moment: moment,
            window: window,
            held: { [sets] choice in choice[entity].flatMap { sets[$0] } ?? .none },
            unplaced: unplaced,
            reader: reader,
            failing: failing
        )
        let forms = SharedStageReader(map: map, reader: reader).constraints(binding: rule)
        
        return outside + forms + [DefinitionalForm(.always, definitions: definitions)]
    }
    
    /// Where a proposition fails at every instant of a window read in one stage, on the line of its reading where that
    /// line is the one, as `holding` gives the personal times it holds at on each; `.unknown` where they are not read.
    func missed(
        _ window: StageWindow,
        in key: StageKey,
        holding lines: [(line: StageLine, held: [PersonalStretch])]?
    ) -> [DefinitionalForm] {
        guard let lines, !lines.isEmpty else { return [DefinitionalForm(.unknown)] }
        
        let missed = lines.map { read in
            read.held.flatMap { map.misses(window, in: key, $0, reader: reader) }
        }
        guard lines.count > 1 else { return missed[0] }
        
        return [zip(lines, missed).reduce(DefinitionalForm(.never)) { $0.or($1.0.line.conjoined($1.1)) }]
    }
    
    // MARK: - Private
    /// The instants one of the stages of `frames` holds.
    private static func held(by frames: [StageFrame]) -> InstantSet {
        .any(frames.map { InstantSet($0) })
    }
    
    /// The disjunction with each child held only where none before it does, so that a reading that comes after one
    /// that settled a child is left that child alone; as written where the negation of a child but the last is not
    /// exact.
    private static func exclusive(_ constraint: TimeConstraint) -> TimeConstraint {
        guard case let .disjunction(children) = constraint.formula else { return constraint }
        
        var earlier: [TimeFormula] = []
        var exclusive: [TimeFormula] = []
        for (index, child) in children.enumerated() {
            exclusive.append(.all(earlier + [child]))
            guard index < children.count - 1 else { continue }
            
            let negation = child.negation()
            guard !negation.atoms.contains(where: \.isUnknown) else { return constraint }
            
            earlier.append(negation)
        }
        
        return TimeConstraint(formula: .any(exclusive))
    }
    
    /// The places the event names as references, each over the instants at which the places that contain it exist:
    /// its `place` and each `location` effect's `place` over the event, and each participant entry's `place` over the
    /// entry's presence.
    private func spans(of event: Event, id: String) -> [PlaceSpan] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var spans: [PlaceSpan] = []
        if let place = event.place {
            spans.append(PlaceSpan(place: place, from: start, to: end))
        }
        for effect in event.effects ?? [] {
            if case let .location(_, _, place, _, _) = effect {
                spans.append(PlaceSpan(place: place, from: start, to: end))
            }
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            guard let place = participant.place else { continue }
            
            let from = participant.from == nil ? start : table.node(.entry(id, index: index, .start))
            let to = participant.to == nil ? end : table.node(.entry(id, index: index, .end))
            spans.append(PlaceSpan(place: place, from: from, to: to))
        }
        
        return spans
    }
    
    /// The node at the edge, a node of its own `offset` after the edge's node unless that is 0.
    private func placing(_ edge: WindowEdge) -> (node: Int, atoms: [TimeAtom]) {
        guard edge.offset != 0 else { return (node: edge.node, atoms: []) }
        
        let node = table.makeNode()
        
        return (node: node, atoms: [
            .difference(from: edge.node, to: node, most: Bound(edge.offset)),
            .difference(from: node, to: edge.node, most: Bound(-edge.offset))
        ])
    }
    
    /// Where `exists` or `age` fails at every instant of a window; `nil` for any other proposition or `at`, which
    /// `reading` reads. A place exists only where the places that contain it do: no instant of the window lies in a
    /// stage it may mean and of each place up its chain to the first mover (`StageWindow.missing(_:reader:)`), nor past
    /// it in each set of `instants(past:apart:passed:)`. An age fails where no instant's personal time lies in its
    /// granule, in each stage the reference may mean (`StageMap.misses`).
    private func failing(_ proposition: Proposition) -> [TimeConstraint]? {
        switch proposition {
        case let .exists(entity, stage, at):
            guard let window = window(of: at) else { return nil }
            
            let frames = map.stages(meant: entity, stage: stage, at: nil).compactMap { map.frames[$0] }
            // A place with a stage that holds every instant exists wherever it contains the entity.
            let chain = containers(of: entity).compactMap { container -> [StageFrame]? in
                let held = map.stages(meant: container, stage: nil, at: nil).compactMap { map.frames[$0] }
                
                return held.contains { $0.start == nil && $0.stop == nil } ? nil : held
            }
            guard
                !isTimeless(beyond: entity),
                case let .mover(mover) = containment.climb(from: entity, to: nil)
            else {
                let missed = chain.isEmpty
                    ? frames.map { window.within($0).emptiness(reader: reader) }
                    : [window.missing(.all(([frames] + chain).map(Self.held(by:))), reader: reader)]
                
                return [TimeConstraint(window.definitions)] + missed.flatMap(\.constraints)
            }
            
            let held = ([frames] + chain).map(Self.held(by:))
            let missed = window.missing(.all(held + instants(past: mover, apart: [])), reader: reader)
            
            return [TimeConstraint(window.definitions)] + missed.constraints
            
        case let .age(entity, stage, value, at, calendar):
            guard let window = window(of: at) else { return nil }
            // No age is below the first granule's, so that one fails everywhere.
            guard BigInteger(value) >= reader.firstAge(in: calendar) else { return [] }
            guard
                let count = reader.ageCount(in: calendar),
                let distances = count.distances(at: BigInteger(value))
            else {
                return [.unknown]
            }
            
            var definitions = window.definitions
            let forms = failing(of: entity, stage: stage, at: at, over: window, isReadOutside: false) { key in
                guard let origin = map.frames[key]?.origin else { return nil }
                
                let held = reader.ageBase(of: origin, counted: count)
                let base = held?.start ?? origin
                let young = table.makeNode()
                let old = table.makeNode()
                definitions += (held?.atoms ?? []) + [
                    .difference(from: base, to: young, most: Bound(distances.lowerBound)),
                    .difference(from: young, to: base, most: Bound(-distances.lowerBound)),
                    .difference(from: base, to: old, most: Bound(distances.upperBound)),
                    .difference(from: old, to: base, most: Bound(-distances.upperBound))
                ]
                // The first granule counted from before the personal origin holds the age from the origin on, as
                // personal time below 0 has none.
                let start = base != origin && distances.lowerBound == 0 ? origin : young
                let aged = PersonalStretch(
                    start: (readings: [PersonalPoint(node: start, origin: origin)], absent: .never),
                    ends: [.own((readings: [PersonalPoint(node: old, origin: origin)], absent: .never))]
                )
                
                return [(line: StageLine(condition: .always, stages: [:]), held: [aged])]
            } failing: { node in
                DefinitionalForm(aging(proposition, at: StagePoint(node: node, atoms: []), isNegated: true))
            }
            
            return [TimeConstraint(definitions)] + forms.flatMap(\.constraints)
            
        default:
            return nil
        }
    }
    
    /// A stage the reference may mean holds `from` to `to` in every branch `event` holds in, the same stage in each;
    /// none where a stage that reaches both ways without end there holds every span.
    private func held(_ entity: String, stage: String?, at event: String, from: Int, to: Int) -> TimeConstraint? {
        let branches = map.branches(of: event)
        var alternatives: [[TimeAtom]] = []
        for key in map.stages(meant: entity, stage: stage, at: event) {
            let atoms = branches.flatMap { map.holding(key, in: $0, from: from, to: to) }
            guard !atoms.isEmpty else { return nil }
            
            alternatives.append(atoms)
        }
        
        return TimeConstraint(alternatives: alternatives)
    }
    
    /// The stage the reference to `place` at `event` means holds `from` to `to`, and, in each branch the event holds
    /// in, the stages there of each place that contain it hold each instant of it (`StageCover`).
    private func placing(_ place: String, at event: String, from: Int, to: Int) -> [TimeConstraint] {
        var constraints = [held(place, stage: nil, at: event, from: from, to: to)].compactMap { $0 }
        let span = StayInterval(from: from, ending: StayEnding(node: to, atoms: []))
        for container in containers(of: place) {
            for branch in map.branches(of: event) {
                constraints += cover(of: container, in: map.reading(in: branch)).constraints(over: [span])
            }
        }
        
        return constraints
    }
    
    /// Past the mover, where every place that contains it at `node` exists there: for each stay of a stage of the
    /// mover, the stay is not of the stage or does not hold `node`, or a stage of its place and of each place up that
    /// place's chain to the next mover holds `node`, and so on past that mover. A free mover's position puts it in a
    /// place that exists, or in none. `missed` is where the chain so far does not hold `node`.
    private func existing(
        past mover: String,
        at node: Int,
        missed: TimeConstraint,
        passed: Set<String> = []
    ) -> [TimeConstraint] {
        // A walk back to a mover on it is a cycle at `node`, which no history has (`WhereaboutsReader.cycles(at:)`).
        guard !passed.contains(mover) else { return [] }
        
        var constraints: [TimeConstraint] = []
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            for stay in stays.whereabouts(of: key, in: map) where stay.place != mover {
                let apart = missed.or(meaning(stay, of: key, isNegated: true)).or(stay.outside(node))
                for container in [stay.place] + containers(of: stay.place) where !isTimeless(container) {
                    constraints.append(apart.or(self.held(container, at: node)))
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    constraints += existing(past: next, at: node, missed: apart, passed: passed.union([mover]))
                }
            }
        }
        
        return constraints
    }
    
    /// Past the mover, where a place that contains it at `node` does not exist there: a stay of a stage of the mover
    /// that is of the stage holds `node`, and a stage of neither its place nor a place up that place's chain to the
    /// next mover holds `node`, or so on past that mover. A free mover's position puts it in a place that exists, or
    /// in none.
    private func missing(past mover: String, at node: Int, passed: Set<String> = []) -> TimeConstraint {
        // A walk back to a mover on it is a cycle at `node`, which no history has (`WhereaboutsReader.cycles(at:)`).
        guard !passed.contains(mover) else { return .never }
        
        var result = TimeConstraint.never
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            for stay in stays.whereabouts(of: key, in: map) where stay.place != mover {
                var absent = TimeConstraint.never
                for container in [stay.place] + containers(of: stay.place) {
                    absent = absent.or(self.held(container, at: node).negation())
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    absent = absent.or(missing(past: next, at: node, passed: passed.union([mover])))
                }
                result = result.or(meaning(stay, of: key, isNegated: false).and(stay.inside(node)).and(absent))
            }
        }
        
        return result
    }
    
    /// Past the mover, the stages of each place that contains the intervals' common instants there hold each: for each
    /// stay of a stage of the mover, the stay is not of the stage or misses one of `intervals` (one-dimensional Helly:
    /// intervals share an instant where each two do), or the stages of its place and of each place up its chain to the
    /// next mover hold each shared instant (`StageCover`), and so on past that mover. A free position puts it in a
    /// place that exists, or in none. `missed` is where the intervals share no instant.
    private func existing(
        past mover: String,
        sharing intervals: [StayInterval],
        missed: TimeConstraint,
        passed: Set<String> = []
    ) -> [TimeConstraint] {
        guard !passed.contains(mover) else { return [] }
        
        var constraints: [TimeConstraint] = []
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            for stay in stays.whereabouts(of: key, in: map) where stay.place != mover {
                let interval = stay.interval
                let apart = intervals.reduce(missed.or(meaning(stay, of: key, isNegated: true))) { result, other in
                    result.or(other.misses(interval))
                }
                let shared = intervals + [interval]
                for container in [stay.place] + containers(of: stay.place) where !isTimeless(container) {
                    constraints += cover(of: container, in: map).constraints(over: shared).map { apart.or($0) }
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    constraints += existing(past: next, sharing: shared, missed: apart, passed: passed.union([mover]))
                }
            }
        }
        
        return constraints
    }
    
    /// Past the mover, the sets an instant lies in each of where every place that contains the mover there exists: for
    /// each stay of its stages and each place up the stay's place's chain to the next mover, `apart`, the stay not of
    /// the stage or not holding, or a stage of the place; and so on past the next mover. A free mover's position puts
    /// it in a place that exists, or in none. A walk back to a mover on it is a cycle at the instants its stays share,
    /// which no history has (`WhereaboutsReader.cycles(at:)`), so it adds no set.
    private func instants(
        past mover: String,
        apart: [InstantSet],
        passed: Set<String> = []
    ) -> [InstantSet] {
        guard !passed.contains(mover) else { return [] }
        
        var sets: [InstantSet] = []
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            // A stay at the mover itself puts it in no other place.
            for stay in stays.whereabouts(of: key, in: map) where stay.place != mover {
                let away = apart + stay.outsideStretches().map(InstantSet.stretch) + [.condition(
                    holds: meaning(stay, of: key, isNegated: true),
                    fails: meaning(stay, of: key, isNegated: false)
                )]
                for container in [stay.place] + containers(of: stay.place) where !isTimeless(container) {
                    let frames = map.stages(meant: container, stage: nil, at: nil).compactMap { map.frames[$0] }
                    sets.append(.any(away + [Self.held(by: frames)]))
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    sets += instants(past: next, apart: away, passed: passed.union([mover]))
                }
            }
        }
        
        return sets
    }
    
    /// The personal times a reference meaning one of `stages` reads at `node`, in each, with the line of its reading.
    private func lines(
        of stages: [StageKey],
        at node: Int
    ) -> [(point: PersonalPoint, line: [String?: Set<StageKey>]?)] {
        stages.flatMap { key in
            map.personal(at: node, in: key).flatMap { lines(of: key, reading: $0) }
        }
    }
    
    /// The point, read in the stage, on each line of the stage's reading where that line is the one; once with `nil`
    /// where the lines are not known.
    private func lines(
        of key: StageKey,
        reading point: PersonalPoint
    ) -> [(point: PersonalPoint, line: [String?: Set<StageKey>]?)] {
        guard let lines = map.lines(of: key) else { return [(point: point, line: nil)] }
        
        return lines.map { line in
            let read = PersonalPoint(
                node: point.node,
                origin: point.origin,
                condition: .all([point.condition, line.condition])
            )
            
            return (point: read, line: line.stages)
        }
    }
    
    /// Whether what the reference reads at its event is not one stage's personal time run on with world time. The
    /// history picks the stage, where the reference has no `stage` and may mean more than one: one that holds it, or,
    /// in an event that holds the entity's stop alone, the one the stop is picked for. Or its one stage goes on in
    /// another in the branch `map` reads, so from its stop on its personal time stays.
    private func isUnsettled(_ reference: EventReference, among stages: [StageKey], in map: StageMap) -> Bool {
        guard reference.stage != nil || stages.count == 1 else { return true }
        // An event that starts or stops the stage holds an instant of it at its end.
        let isAtEdge = reference.stage == nil
            ? map.fixesStage(of: reference.entity, at: reference.event)
            : map.stopStages(of: reference.entity, at: reference.event) == stages
        
        return !isAtEdge && stages.contains { map.isContinued($0) }
    }
    
    /// What a reference that may mean any of the pick's stages reads at `node`, in the branch `map` reads, each
    /// alternative with its stage: the personal time of a stage `holding` holds, where the pick names it, and where
    /// none is so held, that of the entity out of world time (`outside(among:at:in:hasLapse:)`).
    private func meanings(
        of pick: StagePick,
        holding: (StageKey) -> [TimeAtom],
        at node: Int,
        in map: StageMap,
        hasLapse: Bool = false
    ) -> [(point: PersonalPoint, key: StageKey)] {
        var meanings: [(point: PersonalPoint, key: StageKey)] = []
        for key in pick.stages {
            let held = (pick.picking(key) + holding(key)).map { TimeFormula.atom($0) }
            for personal in map.personal(at: node, in: key) {
                let condition = TimeFormula.all([personal.condition] + held)
                let point = PersonalPoint(node: node, origin: personal.origin, condition: condition)
                meanings.append((point: point, key: key))
            }
        }
        let held = TimeConstraint(alternatives: pick.stages.map(holding)).negation().formula
        let outside = outside(among: pick.stages, at: node, in: map, hasLapse: hasLapse).map { read in
            let point = read.point
            let condition = TimeFormula.all([held, point.condition])
            
            return (point: PersonalPoint(node: point.node, origin: point.origin, condition: condition), key: read.key)
        }
        
        return meanings + outside
    }
    
    /// What the entity reads at `node` out of world time, among `stages`: the stage, of those whose stop is not later
    /// than `node`, with the most personal time at its stop, the first where several have as much; at its stop where
    /// a start in the branch is `from` the stop, else grown by the time since. Where no stop is that early, the first
    /// stage run back with world time. Each alternative holds where it is the one read. Where `hasLapse`, a reading at
    /// the stop is from an origin as far before `node`, so a lapse is as long after `node` as after the stop.
    private func outside(
        among stages: [StageKey],
        at node: Int,
        in map: StageMap,
        hasLapse: Bool = false
    ) -> [(point: PersonalPoint, key: StageKey)] {
        let stops = stages.compactMap { key in map.frames[key]?.stop.map { (key: key, node: $0) } }
        let atStops = stops.map { stop in
            map.lastOrigins(of: stop.key, in: map.branch).map { last in
                PersonalPoint(node: stop.node, origin: last.origin, condition: last.condition)
            }
        }
        var outside: [(point: PersonalPoint, key: StageKey)] = []
        for (index, stop) in stops.enumerated() {
            let reached = TimeFormula.atom(.difference(from: node, to: stop.node, most: Bound(0)))
            let isContinued = map.isContinued(stop.key)
            for at in atStops[index] {
                var greatest = [at.condition, reached]
                for (other, otherStop) in stops.enumerated() where other != index {
                    let later = TimeFormula.atom(.difference(
                        from: otherStop.node,
                        to: node,
                        most: Bound(0, isStrict: true)
                    ))
                    let less = atStops[other].map { $0.isAtMost(at, isStrict: other < index).formula }
                    greatest.append(.any([later] + less))
                }
                var point = PersonalPoint(node: node, origin: at.origin, condition: .all(greatest))
                if isContinued, hasLapse {
                    let origin = table.makeNode()
                    let isAsFar = TimeFormula.atom(.link(DifferenceLink(
                        from: origin,
                        to: node,
                        baseFrom: at.origin,
                        baseTo: at.node,
                        range: DistanceRange(least: Bound(0), most: Bound(0))
                    )))
                    point = PersonalPoint(node: node, origin: origin, condition: .all(greatest + [isAsFar]))
                } else if isContinued {
                    point = PersonalPoint(node: at.node, origin: at.origin, condition: .all(greatest))
                }
                outside.append((point: point, key: stop.key))
            }
        }
        if let first = stages.first, let frame = map.frames[first] {
            let early = stops.map { stop in
                TimeFormula.atom(.difference(from: stop.node, to: node, most: Bound(0, isStrict: true)))
            }
            outside.append((point: PersonalPoint(node: node, origin: frame.origin, condition: .all(early)), key: first))
        }
        
        return outside
    }
    
    /// What a reference that may mean any of `stages` reads at the instants of `window` out of world time, as
    /// `outside(among:at:in:)` reads one: before every start, the first stage run back; past a stop, the stage whose
    /// stop is not later, with the most personal time at it, the first where several have as much, grown with world
    /// time from it, or held at it where a start is `from` it. Each reads the instants no stage holds where it is the
    /// one read, `otherwise` where its personal time at its stop is read otherwise.
    private func outside(
        among stages: [StageKey],
        in window: StageWindow
    ) -> [(key: StageKey, window: StageWindow, otherwise: DefinitionalForm)] {
        let frames = stages.compactMap { key in map.frames[key].map { (key: key, frame: $0) } }
        var readings: [(key: StageKey, window: StageWindow, otherwise: DefinitionalForm)] = []
        let starts = frames.compactMap(\.frame.start)
        if let first = stages.first, let frame = map.frames[first], starts.count == frames.count {
            let before = starts.map { (node: $0, isInclusive: false) }
            let read = window.narrowed(after: [], before: before, from: frame.origin)
            readings.append((key: first, window: read, otherwise: DefinitionalForm(.never)))
        }
        let unheld = frames.map { held -> InstantSet in
            let before = held.frame.start.map { start in
                TimeStretch(lower: nil, upper: (node: start, isInclusive: false), condition: .always)
            }
            let past = held.frame.stop.map { stop in
                TimeStretch(lower: (node: stop, isInclusive: false), upper: nil, condition: map.lying(stop))
            }
            
            return .any([before, past].compactMap { $0.map(InstantSet.stretch) })
        }
        let stops = frames.compactMap { held in held.frame.stop.map { (key: held.key, node: $0) } }
        let atStops = stops.map { stop in
            map.lastOrigins(of: stop.key, in: map.branch).map { last in
                PersonalPoint(node: stop.node, origin: last.origin, condition: last.condition)
            }
        }
        for (index, stop) in stops.enumerated() {
            let past = TimeStretch(
                lower: (node: stop.node, isInclusive: false),
                upper: nil,
                condition: map.lying(stop.node)
            )
            for at in atStops[index] {
                var sets = zip(frames, unheld).map { $0.key == stop.key ? .stretch(past) : $1 }
                for (other, otherStop) in stops.enumerated() where other != index {
                    let less = atStops[other].map { $0.isAtMost(at, isStrict: other < index).formula }
                    let early = TimeStretch(
                        lower: nil,
                        upper: (node: otherStop.node, isInclusive: false),
                        condition: .always
                    )
                    let least = TimeConstraint(formula: .any(less))
                    sets.append(.any([.stretch(early), .condition(holds: least, fails: least.negation())]))
                }
                let read = window.narrowed(into: .all(sets), from: at.origin)
                let otherwise = DefinitionalForm(TimeConstraint(formula: at.condition).negation())
                guard map.isContinued(stop.key) else {
                    readings.append((key: stop.key, window: read, otherwise: otherwise))
                    continue
                }
                
                let held = StageWindow(
                    definitions: window.definitions,
                    lowers: [(node: stop.node, isInclusive: true)],
                    uppers: [(node: stop.node, isInclusive: true)],
                    origin: at.origin
                )
                readings.append((key: stop.key, window: held, otherwise: otherwise.or(read.emptiness(reader: reader))))
            }
        }
        
        return readings
    }
    
    /// The stages of the place in the branch `map` reads.
    private func cover(of place: String, in map: StageMap) -> StageCover {
        StageCover(frames: map.stages(meant: place, stage: nil, at: nil).compactMap { map.frames[$0] })
    }
    
    /// The places that contain `place` in every history: those up its `within` chain to the first mover, that one
    /// included; none for a mover. Past a mover, what contains it differs between instants and histories.
    private func containers(of place: String) -> [String] {
        guard !containment.movers.contains(place) else { return [] }
        
        var containers: [String] = []
        for container in containment.containers(of: place) {
            containers.append(container)
            guard !containment.movers.contains(container) else { break }
        }
        
        return containers
    }
    
    /// Whether every place that may contain `place` at some instant past those `containers(of:)` gives holds every
    /// instant (`PlaceContainment.possibleContainers`): past a free mover any other place may, as its position may
    /// lie anywhere between its stays.
    private func isTimeless(beyond place: String) -> Bool {
        let chain = [place] + containers(of: place)
        guard chain.contains(where: containment.movers.contains) else { return true }
        
        return containment.possibleContainers(of: place).filter { !chain.contains($0) }.allSatisfy { isTimeless($0) }
    }
    
    /// No history puts a place inside a place it contains: a stay of `entity` at `place` where `entity` is a place that
    /// contains `place` in every history and is not it leaves none. Where a mover lies between,
    /// `WhereaboutsReader.cycles(at:)` reads it.
    private func cycling(_ entity: String, at place: String) -> [TimeConstraint] {
        guard entity != place, case .reached = containment.climb(from: place, to: entity) else { return [] }
        
        return [.never]
    }
    
    /// The stop and the stops before it that may share a stage with it are those of the stages one of their ways
    /// (`StageMap.stopChoices(of:at:)`) gives, as `stopping(_:at:as:)` gives each.
    private func stopping(_ entity: String, at event: String) -> TimeConstraint {
        let ways = map.stopChoices(of: entity, at: event).map { way in
            way.sorted { $0.key < $1.key }.map { stopParts(entity, at: $0.key, as: $0.value) }
        }
        guard ways.contains(where: { way in way.contains { !$0.lags.isEmpty } }) else {
            return TimeConstraint(alternatives: ways.map { way in way.flatMap(\.atoms) })
        }
        
        return TimeConstraint(formula: .any(ways.map { way in
            .all(way.flatMap { read in read.atoms.map { .atom($0) } + read.lags })
        }))
    }
    
    /// Where the stop of `entity` in `event` is that of the stage `key`: its pick names the stage, the stage holds the
    /// event in each branch the event holds in, the stop of its reading there is the event's end, and the rank there is
    /// the stop's (`StageMap`).
    /// The stop's origin there is the reading's, in `atoms`, or, where the reading may hold a lived stretch, the one
    /// after its stretches (`StageMap.lastOrigins(of:in:)`), in `lags`.
    private func stopParts(
        _ entity: String,
        at event: String,
        as key: StageKey
    ) -> (atoms: [TimeAtom], lags: [TimeFormula]) {
        let start = table.node(.event(event, .start))
        let end = table.node(.event(event, .end))
        var lags: [TimeFormula] = []
        let picking = map.stopPick(of: entity, at: event)?.picking(key) ?? []
        let atoms = picking + map.branches(of: event).flatMap { branch in
            var atoms = map.holding(key, in: branch, from: start, to: end)
            guard let frame = map.frame(of: key, in: branch), let stop = frame.stop else { return atoms }
            
            atoms += equal(stop, end)
            if let lag = map.lag(ofStopOf: entity, at: event, in: branch) {
                if frame.stretches.isEmpty {
                    atoms += equal(lag, frame.origin)
                } else {
                    lags.append(.any(map.lastOrigins(of: key, in: branch).map { last in
                        .all(equal(lag, last.origin).map { .atom($0) } + [last.condition])
                    }))
                }
            }
            
            return atoms + map.ordering(ofStopOf: entity, at: event, as: key, in: branch)
        }
        
        return (atoms: atoms, lags: lags)
    }
    
    /// The participant entry's stage holds its lived stretch, the stage its `stage` names or, where it may mean more
    /// than one, the one its pick names, in every branch its event holds in; and in each reading of a stage it may
    /// mean, personal time grows over it as `StageMap.stretching(_:in:at:lasting:)` gives.
    private func stretching(_ stretch: LivedStretch) -> [TimeConstraint] {
        let branches = map.branches(of: stretch.event)
        var constraints = [TimeConstraint(alternatives: stretch.pick.stages.map { key in
            stretch.pick.picking(key) + branches.flatMap {
                map.holding(key, in: $0, from: stretch.start, to: stretch.end)
            }
        })]
        let range = reader.lasting(stretch.span)
        for branch in branches {
            for key in stretch.pick.stages {
                guard let index = map.frame(of: key, in: branch)?.stretches.firstIndex(where: { $0.stretch == stretch })
                else {
                    continue
                }
                
                constraints.append(map.stretching(key, in: branch, at: index, lasting: range))
            }
        }
        
        return constraints
    }
    
    /// In each branch the later start holds in, personal time at it is the greatest of those at the stops it continues,
    /// grown by as long as `lived` lasts; `unknown` where it is not read. With `lived` lasting from l to m, each stop
    /// gets a link of at least l and one alternative for each stop a link of at most m, so the constraint holds exactly
    /// where the greatest stop's personal time, so grown, is the start's.
    private func continuing(
        _ entity: String,
        at event: String,
        from stops: [String],
        lived: SpanRange?
    ) -> [TimeConstraint] {
        let range = lived.map { reader.lasting($0) } ?? DistanceRange(least: Bound(0), most: Bound(0))
        var atoms: [TimeAtom] = []
        var greatest: [TimeConstraint] = []
        for branch in map.branches(of: event) {
            guard
                let frame = map.frame(of: StageKey(entity: entity, start: event), in: branch),
                let start = frame.start
            else {
                atoms.append(.unknown)
                continue
            }
            
            var links: [DifferenceLink] = []
            for stop in stops {
                guard
                    let read = map.readBranch(ofStop: stop, from: branch).first,
                    let lag = map.lag(ofStopOf: entity, at: stop, in: read)
                else {
                    break
                }
                
                links.append(DifferenceLink(
                    from: frame.origin,
                    to: start,
                    baseFrom: lag,
                    baseTo: table.node(.event(stop, .end)),
                    range: range
                ))
            }
            guard links.count == stops.count else {
                atoms.append(.unknown)
                continue
            }
            guard links.count > 1 else {
                atoms += links.map { .link($0) }
                continue
            }
            
            for link in links {
                atoms.append(.link(DifferenceLink(
                    from: link.from,
                    to: link.to,
                    baseFrom: link.baseFrom,
                    baseTo: link.baseTo,
                    range: DistanceRange(least: range.least, most: nil)
                )))
            }
            greatest.append(TimeConstraint(alternatives: links.map { [.link($0)] }))
        }
        
        return (atoms.isEmpty ? [] : [TimeConstraint(atoms)]) + greatest
    }
    
    /// A reference without `stage` means one of the stages that hold the point, as the history picks at that instant,
    /// and the entity out of world time where none does. So the proposition holds where the stage picked holds the
    /// point and the proposition holds in it, and fails where no stage holds it or the one picked does and the
    /// proposition fails in it. `age` and `lived` fail out of world time. `unknown` where this stage cannot state it.
    private func reading(_ proposition: Proposition, isNegated: Bool) -> TimeConstraint {
        switch proposition {
        case let .age(_, _, _, at, _):
            guard let point = point(of: at, isNegated: isNegated) else { return .unknown }
            
            return aging(proposition, at: point, isNegated: isNegated)
            
        case let .lived(entity, stage, from, to, value):
            return living(
                entity,
                stage: stage,
                from: reader.node(of: from),
                to: reader.node(of: to),
                value,
                isNegated: isNegated
            )
            
        default:
            return .unknown
        }
    }
    
    /// Where an `age` proposition holds at the instant `point`, or fails, in the stage its reference means there.
    private func aging(_ proposition: Proposition, at point: StagePoint, isNegated: Bool) -> TimeConstraint {
        guard
            case let .age(entity, stage, value, _, calendar) = proposition,
            let count = reader.ageCount(in: calendar)
        else {
            return .unknown
        }
        
        let (pick, agreement) = map.pick(of: entity, stage: stage, at: point.node)
        var definitions: [TimeAtom] = []
        var guards: [TimeFormula] = []
        var bodies: [[TimeAtom]] = []
        for key in pick.stages {
            let holding = meaning(key, by: pick, at: point.node).map { TimeFormula.atom($0) }
            for (index, personal) in map.personal(at: point.node, in: key).enumerated() {
                let aged = aging(key, at: personal, value, count)
                if index == 0 {
                    definitions += aged.definitions
                }
                guards.append(.all(holding + [personal.condition]))
                bodies.append(aged.atoms)
            }
        }
        let picked = picking(
            guards,
            bodies: bodies,
            point: point,
            isNegated: isNegated,
            outside: TimeConstraint(alternatives: pick.stages.map {
                map.holding($0, from: point.node, to: point.node)
            }).negation()
        ).and(agreement)
        
        // The bases ages are counted from hold on either side.
        return definitions.isEmpty ? picked : TimeConstraint(definitions).and(picked)
    }
    
    /// One alternative for each stage the reference may mean: the reference means the stage at the point (`guards`) and
    /// the proposition holds in it (`bodies`). Negated: no stage holds the point, `outside`, or the reference means one
    /// there and the proposition fails in it.
    private func picking(
        _ guards: [TimeFormula],
        bodies: [[TimeAtom]],
        point: StagePoint,
        isNegated: Bool,
        outside: TimeConstraint? = nil
    ) -> TimeConstraint {
        guard isNegated else {
            return TimeConstraint(formula: .any(zip(guards, bodies).map { holding, body in
                .all(point.atoms.map { .atom($0) } + [holding] + body.map { .atom($0) })
            }))
        }
        
        var result = outside ?? TimeConstraint(formula: .any(guards)).negation()
        for (holding, body) in zip(guards, bodies) {
            result = result.or(TimeConstraint(formula: holding).and(TimeConstraint(body).negation()))
        }
        
        return result
    }
    
    /// The stage is `value` at the personal point as `count` counts it: its personal time is from `value` less the
    /// first age lengths after the base, read from the stage's origin, up to, not including, one more, and, where the
    /// base is the start of a granule holding the origin, not below 0. `definitions` place the base, and hold whether
    /// or not the age does.
    private func aging(
        _ key: StageKey,
        at point: PersonalPoint,
        _ value: Int,
        _ count: AgeCount
    ) -> (atoms: [TimeAtom], definitions: [TimeAtom]) {
        guard let origin = map.frames[key]?.origin else { return (atoms: [.unknown], definitions: []) }
        
        let node = point.node
        guard let distances = count.distances(at: BigInteger(value)) else { return (atoms: [.never], definitions: []) }
        
        let held = reader.ageBase(of: origin, counted: count)
        let base = held?.start ?? origin
        var atoms: [TimeAtom]
        if point.origin == origin {
            atoms = [
                .difference(from: node, to: base, most: Bound(-distances.lowerBound)),
                .difference(from: base, to: node, most: Bound(distances.upperBound, isStrict: true))
            ]
        } else if held == nil {
            atoms = [
                .difference(from: node, to: point.origin, most: Bound(-distances.lowerBound)),
                .difference(from: point.origin, to: node, most: Bound(distances.upperBound, isStrict: true))
            ]
        } else {
            atoms = [.link(DifferenceLink(
                from: point.origin,
                to: node,
                baseFrom: origin,
                baseTo: base,
                range: DistanceRange(
                    least: Bound(distances.lowerBound),
                    most: Bound(distances.upperBound, isStrict: true)
                )
            ))]
        }
        if held != nil {
            atoms.append(.difference(from: node, to: point.origin, most: Bound(0)))
        }
        
        return (atoms: atoms, definitions: held?.atoms ?? [])
    }
    
    /// Personal time at `to` less that at `from`, each in a stage holding its point, lasts as long as the span: a
    /// distance where both are read from one personal origin (`StageMap.personal(at:in:)`), and a link of the two
    /// origins otherwise. It fails where no stage holds either point.
    private func living(
        _ entity: String,
        stage: String?,
        from: Int,
        to: Int,
        _ value: SpanRange,
        isNegated: Bool
    ) -> TimeConstraint {
        let range = reader.lasting(value)
        let earlierPick = map.pick(of: entity, stage: stage, at: from)
        let laterPick = map.pick(of: entity, stage: stage, at: to)
        let stages = earlierPick.pick.stages
        let atFrom = stages.map { map.personal(at: from, in: $0) }
        let atTo = stages.map { map.personal(at: to, in: $0) }
        var guards: [TimeFormula] = []
        var bodies: [[TimeAtom]] = []
        for (first, earlier) in zip(stages, atFrom) {
            for (second, later) in zip(stages, atTo) {
                let holding = meaning(first, by: earlierPick.pick, at: from)
                    + meaning(second, by: laterPick.pick, at: to)
                for start in earlier {
                    for end in later {
                        let link = DifferenceLink(
                            from: end.origin,
                            to: to,
                            baseFrom: start.origin,
                            baseTo: from,
                            range: range
                        )
                        guards.append(.all(holding.map { .atom($0) } + [start.condition, end.condition]))
                        bodies.append(start.origin == end.origin ? lasting(range, from: from, to: to) : [.link(link)])
                    }
                }
            }
        }
        var outside: TimeConstraint?
        if isNegated {
            let atFrom = TimeConstraint(alternatives: stages.map { map.holding($0, from: from, to: from) })
            let atTo = TimeConstraint(alternatives: stages.map { map.holding($0, from: to, to: to) })
            outside = atFrom.negation().or(atTo.negation())
        }
        
        return picking(
            guards,
            bodies: bodies,
            point: StagePoint(node: from, atoms: []),
            isNegated: isNegated,
            outside: outside
        ).and(earlierPick.agreement).and(laterPick.agreement)
    }
    
    private func lasting(_ range: DistanceRange, from: Int, to: Int) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        if let most = range.most {
            atoms.append(.difference(from: from, to: to, most: most))
        }
        if let least = range.least {
            atoms.append(.difference(from: to, to: from, most: Bound(-least.value, isStrict: least.isStrict)))
        }
        
        return atoms
    }
    
    private func equal(_ first: Int, _ second: Int) -> [TimeAtom] {
        [.difference(from: first, to: second, most: Bound(0)), .difference(from: second, to: first, most: Bound(0))]
    }
}
