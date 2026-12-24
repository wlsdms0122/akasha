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
    
    // MARK: - Initializer
    init(map: StageMap, table: PointTable, reader: TimeFormReader, containment: PlaceContainment) {
        self.map = map
        self.table = table
        self.reader = reader
        self.containment = containment
    }
    
    // MARK: - Public
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var constraints: [TimeConstraint] = []
        if let place = event.place {
            constraints += [held(place, stage: nil, at: id, from: start, to: end)].compactMap { $0 }
        }
        for effect in event.effects ?? [] {
            if case let .location(entity, stage, place, _, _) = effect {
                constraints += [held(place, stage: nil, at: id, from: start, to: end)].compactMap { $0 }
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
                constraints += [held(place, stage: nil, at: id, from: from, to: to)].compactMap { $0 }
            }
            if let place = participant.place ?? event.place {
                constraints += cycling(participant.entity, at: place)
            }
        }
        
        return constraints
    }
    
    /// The constraint a time proposition of stages makes, or its negation; `.unknown` where this stage cannot state it.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        if isNegated, let failing = failing(proposition) {
            return failing
        }
        
        return [reading(proposition, isNegated: isNegated)]
    }
    
    /// Whether the place has a stage in the map's branch and every one holds every instant. A place with no stage there
    /// holds no instant.
    func isTimeless(_ place: String) -> Bool {
        let stages = map.stages(meant: place, stage: nil, at: nil)
        
        return !stages.isEmpty && stages.allSatisfy { key in
            map.frames[key].map { $0.start == nil && $0.stop == nil } ?? true
        }
    }
    
    /// Where the position the node `position` names lies at `node` somewhere no record names or at a place that exists
    /// there: at none that is not timeless, or a stage of it holds `node`.
    func allowing(_ position: Int, at node: Int) -> TimeConstraint {
        var result = TimeConstraint.always
        for (index, place) in containment.places.enumerated() where !isTimeless(place) {
            let number = index + 1
            let outside = ChoiceTable.position(position, in: number...number, isNegated: true)
            // The children exclude each other, so where a position is read again its clause is left one child and
            // settled rather than branched on twice.
            let inside = ChoiceTable.position(position, in: number...number, isNegated: false)
            result = result.and(outside.or(inside.and(Self.exclusive(held(place, at: node)))))
        }
        
        return result
    }
    
    /// Where a stage of the place holds `node`.
    func held(_ place: String, at node: Int) -> TimeConstraint {
        TimeConstraint(alternatives: map.stages(meant: place, stage: nil, at: nil).map {
            map.holding($0, from: node, to: node)
        })
    }
    
    /// Where the stay is of the stage: the reference of its entry or effect means it, and it holds some instant. A
    /// lasting stay `within` gives is of its stage where it holds one.
    func meaning(_ stay: Whereabout, of key: StageKey, isNegated: Bool) -> TimeConstraint {
        let nonempty = stay.nonempty(isNegated: isNegated)
        guard let reference = stay.reference else { return nonempty }
        
        let meant = meaning(key, by: reference, isHeld: true, isNegated: isNegated)
        
        return isNegated ? meant.or(nonempty) : meant.and(nonempty)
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
        
        let meanings = meanings(
            of: pick,
            outside: pick,
            holding: { map.holding($0, from: node, to: node) },
            at: node,
            in: map
        )
        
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
            outside: map.outsidePick(by: reference),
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
            let reading = map.reading(in: branch)
            let isUnsettled = isUnsettled(reference, among: stages, in: reading)
            let outside = isUnsettled ? reading.outsidePick(by: reference) : StagePick(stages: [], node: nil)
            let keys = Set(stages + outside.stages).filter { key in
                line[branch]?.contains(key) == true && map.frame(of: key, in: branch) != nil
            }
            guard !keys.isEmpty else { continue }
            guard isUnsettled else {
                reads.append((readings: keys.flatMap { reading.personal(at: node, in: $0) }, absent: .never))
                continue
            }
            
            let meanings = meanings(
                of: pick,
                outside: outside,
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
    
    /// Where a proposition of personal time of `entity` fails at every instant of the window of `moment`, in the stage
    /// a history means at each, and out of world time as well where `isReadOutside`: read here where one stage alone
    /// may be meant, and else by `SharedStageReader`. `holding` gives the personal times it holds at on each line of a
    /// stage's reading, `nil` where they are not read, and `failing` where it fails at the instant of a node.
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
        let outsideReader = OutOfWorldReader(stages: stages, map: map)
        let isRead = isReadOutside && stage == nil
        let isPicked = isRead && !outsideReader.isSettled
        let outside = !isRead || isPicked ? [] : readings(by: outsideReader, in: window).flatMap { reading in
            let lines = held.first { $0.key == reading.key }?.lines
            
            return missed(reading.window, in: reading.key, holding: lines).map { $0.or(reading.otherwise) }
        }
        guard stage == nil, stages.count > 1 else {
            return outside + held.flatMap { key, lines in
                map.frames[key].map { missed(window.within($0), in: key, holding: lines) } ?? []
            }
        }
        
        var sets: [StageMeaning: InstantSet] = [:]
        var unplaced: [(key: StageKey, missed: (InstantSet) -> [DefinitionalForm])] = []
        var definitions: [TimeConstraint] = []
        for (key, lines) in held {
            guard let frame = map.frames[key] else { continue }
            if isPicked {
                let read = instants(outOf: key, by: outsideReader, holding: lines)
                sets[.outOfWorld(key)] = read.set
                definitions += read.definitions
            }
            guard let lines, !lines.isEmpty, frame.stretches.isEmpty else {
                unplaced.append((key: key, missed: { [self] set in
                    missed(window.within(frame).narrowed(into: set, from: frame.origin), in: key, holding: lines)
                }))
                continue
            }
            
            let placer = PersonalPointPlacer(origin: frame.origin, reader: reader, table: table)
            sets[.held(key)] = .cases(lines.map { line, stretches in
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
            isPickedOutside: isPicked,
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
    /// `reading` reads. An entity exists at none where no stage the reference may mean holds one. An age fails where no
    /// instant's personal time lies in its granule, in each stage the reference may mean (`StageMap.misses`).
    private func failing(_ proposition: Proposition) -> [TimeConstraint]? {
        switch proposition {
        case let .exists(entity, stage, at):
            guard let window = window(of: at) else { return nil }
            
            let missed = map.stages(meant: entity, stage: stage, at: nil).compactMap { map.frames[$0] }
                .map { window.within($0).emptiness(reader: reader) }
            
            return [TimeConstraint(window.definitions)] + missed.flatMap(\.constraints)
            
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
    
    /// Whether what the reference reads at its event, in the branch `map` reads, is not one stage's personal time run
    /// on with world time: the history picks the stage, or the stage goes on in another there, so from its stop on its
    /// personal time stays. An event that holds the entity's start or stop alone holds an instant of the stage it
    /// begins or ends at its end.
    private func isUnsettled(_ reference: EventReference, among stages: [StageKey], in map: StageMap) -> Bool {
        guard reference.stage == nil else {
            let isAtEdge = map.stopStages(of: reference.entity, at: reference.event) == stages
            
            return !isAtEdge && stages.contains { !map.continued($0).isNever }
        }
        guard !map.fixesStage(of: reference.entity, at: reference.event) else { return stages.count > 1 }
        
        return map.stages(meant: reference.entity, stage: nil, at: nil).count > 1
    }
    
    /// What a reference that may mean any of the pick's stages reads at `node`, in the branch `map` reads, each
    /// alternative with its stage: the personal time of a stage `holding` holds, where the pick names it, and where
    /// none is so held, that of the entity out of world time, in one of the stages of `outside`
    /// (`readings(by:picking:at:in:hasLapse:)`).
    private func meanings(
        of pick: StagePick,
        outside: StagePick,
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
        let unheld = TimeConstraint(alternatives: pick.stages.map(holding)).negation().formula
        let read = readings(
            by: OutOfWorldReader(stages: outside.stages, map: map),
            picking: outside,
            at: node,
            in: map,
            hasLapse: hasLapse
        )
        
        return meanings + read.map { read in
            let condition = TimeFormula.all([unheld, read.point.condition])
            let point = PersonalPoint(node: read.point.node, origin: read.point.origin, condition: condition)
            
            return (point: point, key: read.key)
        }
    }
    
    /// What the entity reads at `node` out of world time, in a stage `outside` may read there, the one `pick` names
    /// where a history chooses: ended, at its stop where a start in the branch is `from` the stop, else grown by the
    /// time since; and not started, run back with world time. Each alternative holds where it is the one read. Where
    /// `hasLapse`, a reading at the stop is from an origin as far before `node`, so a lapse is as long after `node` as
    /// after the stop.
    private func readings(
        by outside: OutOfWorldReader,
        picking pick: StagePick,
        at node: Int,
        in map: StageMap,
        hasLapse: Bool
    ) -> [(point: PersonalPoint, key: StageKey)] {
        let isSettled = outside.isSettled
        var readings: [(point: PersonalPoint, key: StageKey)] = []
        for key in outside.stages {
            guard let frame = map.frames[key] else { continue }
            
            func add(_ point: Int, from origin: Int, where conditions: [TimeFormula]) {
                let picked = isSettled ? [] : pick.picking(key).map { TimeFormula.atom($0) }
                let condition = TimeFormula.all(picked + conditions)
                if !condition.isNever {
                    readings.append((point: PersonalPoint(node: point, origin: origin, condition: condition), key: key))
                }
            }
            
            add(node, from: frame.origin, where: [outside.unstarted(key, at: node)])
            guard let stop = frame.stop else { continue }
            
            let ended = outside.ended(key, at: node)
            let continued = map.continued(key)
            for last in map.lastOrigins(of: key, in: map.branch) {
                add(node, from: last.origin, where: [last.condition, ended, continued.negation()])
                guard hasLapse, !continued.isNever else {
                    add(stop, from: last.origin, where: [last.condition, ended, continued])
                    continue
                }
                
                let origin = table.makeNode()
                let isAsFar = TimeFormula.atom(.link(DifferenceLink(
                    from: origin,
                    to: node,
                    baseFrom: last.origin,
                    baseTo: stop,
                    range: DistanceRange(least: Bound(0), most: Bound(0))
                )))
                add(node, from: origin, where: [last.condition, ended, continued, isAsFar])
            }
        }
        
        return readings
    }
    
    /// What the reference reads at the instants of `window` out of world time where one stage alone is read at each, as
    /// `readings(by:picking:at:in:hasLapse:)` reads one: the stage run back from its start, grown with world time from
    /// its stop, or held at it where a start is `from` it. Each reads the instants no stage holds where it is the one
    /// read, `otherwise` where its personal time is read otherwise.
    private func readings(
        by outside: OutOfWorldReader,
        in window: StageWindow
    ) -> [(key: StageKey, window: StageWindow, otherwise: DefinitionalForm)] {
        let frames = outside.stages.compactMap { map.frames[$0] }
        let unheld = frames.map(unheld)
        // No stage is ended and none holds the instant exactly before every start.
        let starts = frames.compactMap(\.start)
        var readings: [(key: StageKey, window: StageWindow, otherwise: DefinitionalForm)] = []
        for key in outside.stages {
            guard let frame = map.frames[key] else { continue }
            
            let isFirst = outside.isFirst(key)
            if !isFirst.isNever, starts.count == frames.count {
                let before = window.narrowed(
                    after: [],
                    before: starts.map { (node: $0, isInclusive: false) },
                    from: frame.origin
                )
                let otherwise = DefinitionalForm(TimeConstraint(formula: isFirst.negation()))
                readings.append((key: key, window: before, otherwise: otherwise))
            }
            guard let stop = frame.stop else { continue }
            
            let continued = map.continued(key)
            let past = InstantSet.all(unheld + [outside.past(stop)])
            for last in map.lastOrigins(of: key, in: map.branch) {
                if !continued.isAlways {
                    let otherwise = TimeFormula.any([last.condition.negation(), continued])
                    readings.append((
                        key: key,
                        // No other stage continues one no start is `from`.
                        window: window.narrowed(into: past, from: last.origin),
                        otherwise: DefinitionalForm(TimeConstraint(formula: otherwise))
                    ))
                }
                guard !continued.isNever else { continue }
                
                let held = StageWindow(
                    definitions: window.definitions,
                    lowers: [(node: stop, isInclusive: true)],
                    uppers: [(node: stop, isInclusive: true)],
                    origin: last.origin
                )
                let read = window.narrowed(into: .all([past, outside.read(key)]), from: last.origin)
                let otherwise = TimeFormula.any([last.condition.negation(), continued.negation()])
                readings.append((
                    key: key,
                    window: held,
                    otherwise: DefinitionalForm(TimeConstraint(formula: otherwise)).or(read.emptiness(reader: reader))
                ))
            }
        }
        
        return readings
    }
    
    /// The instants at which the proposition whose personal times `lines` gives on each line of the stage's reading
    /// holds in the stage as the entity out of world time reads it, past its stop or run back from its start, with the
    /// definitions of the nodes they lean on.
    private func instants(
        outOf key: StageKey,
        by outside: OutOfWorldReader,
        holding lines: [(line: StageLine, held: [PersonalStretch])]?
    ) -> (set: InstantSet, definitions: [TimeConstraint]) {
        guard let frame = map.frames[key], let lines, !lines.isEmpty else {
            return (set: .condition(holds: .unknown, fails: .unknown), definitions: [])
        }
        
        var definitions: [TimeConstraint] = []
        func grown(from origin: Int, where condition: TimeFormula) -> [(condition: TimeFormula, set: InstantSet)] {
            let placer = PersonalPointPlacer(origin: origin, reader: reader, table: table)
            let cases = lines.map { line, stretches in
                let set = InstantSet.any(stretches.map { $0.instants(placed: placer.placed) })
                
                return (condition: TimeFormula.all([condition, line.condition]), set: set)
            }
            definitions += placer.definitions
            
            return cases
        }
        let early = InstantSet.cases(grown(from: frame.origin, where: .always), absent: .never)
        var sets = [InstantSet.all([outside.unended, early])]
        if let stop = frame.stop {
            let last = map.lastOrigins(of: key, in: map.branch).flatMap { grown(from: $0.origin, where: $0.condition) }
            let past = InstantSet.cases(last, absent: .never)
            let continued = map.continued(key)
            let atStop = (node: stop, isInclusive: true)
            sets.append(.all([outside.past(stop), .cases([
                (condition: continued.negation(), set: past),
                (condition: continued, set: .condition(
                    holds: TimeConstraint(formula: past.holds(atStop)),
                    fails: TimeConstraint(formula: past.misses(atStop))
                ))
            ], absent: .never)]))
        }
        
        return (set: .any(sets), definitions: definitions)
    }
    
    /// The instants the stage does not hold: those before its start and past its stop.
    private func unheld(_ frame: StageFrame) -> InstantSet {
        let before = frame.start.map { start in
            TimeStretch(lower: nil, upper: (node: start, isInclusive: false), condition: .always)
        }
        let past = frame.stop.map { stop in
            TimeStretch(lower: (node: stop, isInclusive: false), upper: nil, condition: map.lying(stop))
        }
        
        return .any([before, past].compactMap { $0.map(InstantSet.stretch) })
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
        case let .exists(entity, stage, at):
            guard let point = point(of: at, isNegated: isNegated) else { return .unknown }
            
            let guards = map.stages(meant: entity, stage: stage, at: nil).map { key in
                TimeFormula.all(map.holding(key, from: point.node, to: point.node).map { .atom($0) })
            }
            
            return picking(guards, bodies: guards.map { _ in [] }, point: point, isNegated: isNegated)
            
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
