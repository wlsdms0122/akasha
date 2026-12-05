//
//  StageTimeReader.swift
//  Akasha
//

/// Reads the time constraints of stages and personal time (AKASHA-8, Stages and personal time, References to an
/// entity, Personal time): each stop's stage holds its event, each participant entry's stage holds its presence, a
/// later start continues the greatest of its predecessors' personal times, and `exists`, `age` and `lived` read stages
/// and personal time. A place an event names is a reference to it too (AKASHA-4, Event fields read here): the stage
/// it means, and a stage of each place that contains it, holds the event, or, for an entry's `place`, the entry's
/// presence; and the stage of a `location` effect's entity holds its event. A reference that may mean more than one
/// stage is one alternative for each, as a negated window is.
///
/// A time `at` read on its failing side, false at every instant it allows, is read over its instants where they form
/// one interval (`window(of:)`, `StageWindow`), in each stage the reference may mean there, and adds nothing where
/// they do not.
///
/// An event's constraints hold in every branch it holds in, over the readings there (AKASHA-9, Histories): a
/// reference or a stop in it means one stage, the same in each of those branches. A proposition is read in the
/// branch of the map.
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
            }
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            let from = participant.from == nil ? start : table.node(.entry(id, index: index, .start))
            let to = participant.to == nil ? end : table.node(.entry(id, index: index, .end))
            if let constraint = held(participant.entity, stage: participant.stage, at: id, from: from, to: to) {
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
    /// it.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        if isNegated, let failing = failing(proposition) {
            return failing
        }
        if case let .exists(entity, stage, at) = proposition {
            return existing(entity, stage: stage, at: at, isNegated: isNegated)
        }
        
        return [reading(proposition, isNegated: isNegated)]
    }
    
    /// The constraints that a place the event names exists where the places that contain it there do, in the branch
    /// of the map, past the first mover on its chain (AKASHA-4, Event fields read here): its `place`, each `location`
    /// effect's `place` over the event, and each participant entry's `place` over the entry's presence. None where no
    /// mover lies on the chain, as `constraints(of:id:)` reads those places.
    func containing(_ event: Event, id: String) -> [TimeConstraint] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var spans: [(place: String, from: Int, to: Int)] = []
        if let place = event.place {
            spans.append((place: place, from: start, to: end))
        }
        for effect in event.effects ?? [] {
            if case let .location(_, _, place, _, _) = effect {
                spans.append((place: place, from: start, to: end))
            }
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            guard let place = participant.place else { continue }
            
            let from = participant.from == nil ? start : table.node(.entry(id, index: index, .start))
            let to = participant.to == nil ? end : table.node(.entry(id, index: index, .end))
            spans.append((place: place, from: from, to: to))
        }
        
        return spans.flatMap { span -> [TimeConstraint] in
            guard case let .mover(mover) = containment.climb(from: span.place, to: nil) else { return [] }
            
            let interval = StayInterval(from: span.from, ending: StayEnding(node: span.to, atoms: []))
            
            return existing(past: mover, sharing: [interval], missed: .never)
        }
    }
    
    /// Where the stay is of the stage: the reference of its entry or effect means it, over the stay or, for a lasting
    /// stay, at its event's end. A lasting stay `within` gives is of its stage.
    func meaning(_ stay: Whereabout, of key: StageKey, isNegated: Bool) -> TimeConstraint {
        guard let event = stay.event else { return isNegated ? .never : .always }
        
        let end = table.node(.event(event, .end))
        
        return meaning(
            key,
            by: stay.entity,
            named: stay.stage,
            at: event,
            from: stay.isLasting ? end : stay.from ?? end,
            to: stay.isLasting ? end : stay.to ?? end,
            isHeld: true,
            isNegated: isNegated
        )
    }
    
    /// Where a reference to `entity` at `event`, holding `from` to `to`, means `stage`, or where it does not. It is
    /// a constant where the reference can mean that stage alone and `named` names it, the event gives it, or `isHeld`,
    /// as an entry's stage holds its presence; and where it can never mean it. Otherwise it is that the stage holds
    /// the span, or, negated, that the stage does not hold the span or another one does.
    func meaning(
        _ stage: StageKey,
        by entity: String,
        named: String?,
        at event: String,
        from: Int,
        to: Int,
        isHeld: Bool,
        isNegated: Bool
    ) -> TimeConstraint {
        let stages = map.stages(meant: entity, stage: named, at: event)
        guard stages.contains(stage) else { return isNegated ? .always : .never }
        if stages.count == 1, named != nil || isHeld || map.fixesStage(of: entity, at: event) {
            return isNegated ? .never : .always
        }
        
        let holding = TimeConstraint(map.holding(stage, from: from, to: to))
        guard isNegated else { return holding }
        
        let others = stages.filter { $0 != stage }.map { map.holding($0, from: from, to: to) }
        
        return holding.negation().or(TimeConstraint(alternatives: others))
    }
    
    /// Where the stop of `entity` in `event` is that of the stage `key`: the stage holds the event in each branch the
    /// event holds in, the stop of its reading there is the event's end, the origin there is the stop's, and the
    /// reading ranks before those that continue the stop (`StageMap`).
    func stopping(_ entity: String, at event: String, as key: StageKey) -> [TimeAtom] {
        let start = table.node(.event(event, .start))
        let end = table.node(.event(event, .end))
        
        return map.branches(of: event).flatMap { branch in
            var atoms = map.holding(key, in: branch, from: start, to: end)
            guard let frame = map.frame(of: key, in: branch), let stop = frame.stop else { return atoms }
            
            atoms += equal(stop, end)
            if let lag = map.lag(ofStopOf: entity, at: event, in: branch) {
                atoms += equal(lag, frame.origin)
            }
            
            return atoms + map.ordering(ofStopOf: entity, at: event, as: key, in: branch)
        }
    }
    
    /// The personal times a reference to `entity` may read at `node` (AKASHA-8, Personal time): in the stage `stage`
    /// names, in the one an event's single start or stop of it gives, or in any of its stages. Where the entity has
    /// more than one stage, a reference out of world time may also read a stage's personal time at its stop, where a
    /// start in the branch is `from` that stop (AKASHA-9, Personal time across branches).
    func readings(of entity: String, stage: String?, at node: Int, event: String?) -> [PersonalPoint] {
        lines(of: entity, stage: stage, at: node, event: event).map(\.point)
    }
    
    /// The personal times `readings(of:stage:at:event:)` gives, each with the line of its reading (`StageMap`), `nil`
    /// where that is not known.
    func lines(
        of entity: String,
        stage: String?,
        at node: Int,
        event: String?
    ) -> [(point: PersonalPoint, line: [String?: Set<StageKey>]?)] {
        let stages = map.stages(meant: entity, stage: stage, at: event)
        var lines = stages.compactMap { key in
            map.frames[key].map { (point: PersonalPoint(node: node, origin: $0.origin), line: map.line(of: key)) }
        }
        if stage == nil, stages.count > 1 {
            lines += stages.compactMap { key in
                guard let frame = map.frames[key], let stop = frame.stop, map.isContinued(key) else { return nil }
                
                return (point: PersonalPoint(node: stop, origin: frame.origin), line: map.line(of: key))
            }
        }
        
        return lines
    }
    
    /// The personal times a reference to `entity` in `event` may read at `node` in the readings of `line` it counts
    /// in (AKASHA-9, Personal time across branches): each a stage it may mean, read in a branch the event holds in.
    /// None where it counts in no reading of the line, and `nil` where that is not known: a stage it may mean is on
    /// the line in more than one branch, one is on it and another is not, or it may mean none.
    func readings(
        of entity: String,
        stage: String?,
        at node: Int,
        event: String,
        on line: [String?: Set<StageKey>]
    ) -> [PersonalPoint]? {
        let stages = map.stages(meant: entity, stage: stage, at: event)
        let held = map.branches(of: event)
        var counted: [(key: StageKey, branch: String?, frame: StageFrame)] = []
        for key in stages {
            let branches = held.filter { line[$0]?.contains(key) == true }
            guard branches.count <= 1 else { return nil }
            
            if let branch = branches.first, let frame = map.frame(of: key, in: branch) {
                counted.append((key: key, branch: branch, frame: frame))
            }
        }
        guard !stages.isEmpty, counted.isEmpty || counted.count == stages.count else { return nil }
        
        var readings = counted.map { PersonalPoint(node: node, origin: $0.frame.origin) }
        if stage == nil, stages.count > 1 {
            readings += counted.compactMap { counted in
                guard let stop = counted.frame.stop, map.reading(in: counted.branch).isContinued(counted.key) else {
                    return nil
                }
                
                return PersonalPoint(node: stop, origin: counted.frame.origin)
            }
        }
        
        return readings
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
    
    /// The instants a time `at` allows, where they form one interval: each edge of each form bounds them, at a node
    /// of its own where it lies at an offset from its node. `nil` for an anchor, and where a form's instants are not
    /// one interval: it has conditions or exclusions, its outside is not known, or it leans on the granule holding the
    /// point, as a partial date or a part list in any granule does. A span's are those between its points.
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
        for window in reader.windows(of: time, for: probe) {
            guard
                window.isComplementable,
                window.conditions.isEmpty,
                window.exclusions.isEmpty,
                !window.definitions.contains(where: { $0.mentions(probe) })
            else {
                return nil
            }
            
            definitions += window.definitions
            for (edge, isLower) in [(window.lower, true), (window.upper, false)] {
                guard let edge else { continue }
                guard let placed = placing(edge) else { return nil }
                
                definitions += placed.atoms
                if isLower {
                    lowers.append((node: placed.node, isInclusive: edge.isInclusive))
                } else {
                    uppers.append((node: placed.node, isInclusive: edge.isInclusive))
                }
            }
        }
        
        return StageWindow(definitions: definitions, lowers: lowers, uppers: uppers)
    }
    
    /// Each stage a reference to `entity` may mean at an instant of `window`, with the window read in it, and where
    /// another of those stages holds an instant of that, which the reference may mean there instead (AKASHA-8,
    /// References to an entity). Never where `stage` names the stage.
    func readings(
        of entity: String,
        stage: String?,
        in window: StageWindow
    ) -> [(key: StageKey, window: StageWindow, others: TimeConstraint)] {
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        
        return stages.compactMap { key in
            guard let frame = map.frames[key] else { return nil }
            
            let read = window.within(frame)
            var others = TimeConstraint.never
            if stage == nil {
                for other in stages where other != key {
                    guard let otherFrame = map.frames[other] else { continue }
                    
                    others = others.or(read.meeting(otherFrame))
                }
            }
            
            return (key: key, window: read, others: others)
        }
    }
    
    // MARK: - Private
    /// The node at the edge, a node of its own `offset` after the edge's node unless that is 0; `nil` where the offset
    /// has no negation in `Int`'s range.
    private func placing(_ edge: WindowEdge) -> (node: Int, atoms: [TimeAtom])? {
        guard edge.offset != 0 else { return (node: edge.node, atoms: []) }
        guard let back = try? edge.offset.negated() else { return nil }
        
        let node = table.makeNode()
        
        return (node: node, atoms: [
            .difference(from: edge.node, to: node, most: Bound(edge.offset)),
            .difference(from: node, to: edge.node, most: Bound(back))
        ])
    }
    
    /// Where `exists` or `age` fails at every instant of a window whose instants are one interval (AKASHA-8, Time in
    /// propositions): each stage that may be meant there misses the window, or, for `age`, the stretch of its personal
    /// time at that age does, or another stage holds the instants the reference reads in it. `nil` for any other
    /// proposition or `at`, which `reading` reads.
    ///
    /// A place exists only where a stage of each place that contains it holds the instant as well; its failing is
    /// `.unknown` where a container may not exist somewhere.
    private func failing(_ proposition: Proposition) -> [TimeConstraint]? {
        switch proposition {
        case let .exists(entity, stage, at):
            guard let window = window(of: at) else { return nil }
            
            for container in containers(of: entity) {
                let frames = map.stages(meant: container, stage: nil, at: nil).compactMap { map.frames[$0] }
                guard frames.contains(where: { $0.start == nil && $0.stop == nil }) else { return [.unknown] }
            }
            guard isTimeless(beyond: entity) else { return [.unknown] }
            let missed = map.stages(meant: entity, stage: stage, at: nil).compactMap { key in
                map.frames[key].map { window.within($0).emptiness() }
            }
            
            return [TimeConstraint(window.definitions)] + missed
            
        case let .age(entity, stage, value, at, calendar):
            guard let window = window(of: at) else { return nil }
            // No age is below the first granule's, so that one fails everywhere.
            guard value >= reader.firstAge(in: calendar) else { return [] }
            guard
                map.tracksPersonalTime(of: entity),
                let count = try? reader.ageCount(in: calendar),
                let distances = try? count.distances(at: value),
                let backLeast = try? distances.lowerBound.negated(),
                let backMost = try? distances.upperBound.negated()
            else {
                return [.unknown]
            }
            
            var constraints = [TimeConstraint(window.definitions)]
            for reading in readings(of: entity, stage: stage, in: window) {
                let origin = reading.window.origin
                let held: HeldGranule?
                do {
                    held = try reader.ageBase(of: origin, counted: count)
                } catch {
                    constraints.append(.unknown)
                    continue
                }
                let base = held?.start ?? origin
                let young = table.makeNode()
                let old = table.makeNode()
                constraints.append(TimeConstraint((held?.atoms ?? []) + [
                    .difference(from: base, to: young, most: Bound(distances.lowerBound)),
                    .difference(from: young, to: base, most: Bound(backLeast)),
                    .difference(from: base, to: old, most: Bound(distances.upperBound)),
                    .difference(from: old, to: base, most: Bound(backMost))
                ]))
                // The first granule counted from before the personal origin holds the age from the origin on, as
                // personal time below 0 has none.
                let start = base != origin && distances.lowerBound == 0 ? origin : young
                let missed = reading.window.misses(
                    from: [PersonalPoint(node: start, origin: origin)],
                    absent: .never,
                    ends: [(reading: PersonalPoint(node: old, origin: origin), given: .always)],
                    isEndedEarlier: false
                )
                constraints.append(missed.or(reading.others))
            }
            
            return constraints
            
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
    /// in, so does a stage there of each place that contains it.
    private func placing(_ place: String, at event: String, from: Int, to: Int) -> [TimeConstraint] {
        var constraints = [held(place, stage: nil, at: event, from: from, to: to)].compactMap { $0 }
        for container in containers(of: place) {
            for branch in map.branches(of: event) {
                let alternatives = map.reading(in: branch).stages(meant: container, stage: nil, at: nil).map {
                    map.holding($0, in: branch, from: from, to: to)
                }
                guard !alternatives.contains(where: \.isEmpty) else { continue }
                
                constraints.append(TimeConstraint(alternatives: alternatives))
            }
        }
        
        return constraints
    }
    
    /// `exists` at a point: some stage the reference may mean holds it, a stage of each place up the chain to the
    /// first mover holds it, and past that mover each place that contains it there exists (`existing(past:at:)`).
    /// Negated: no stage holds it, or one does and a place that contains it there holds no stage at it.
    private func existing(_ entity: String, stage: String?, at moment: Moment, isNegated: Bool) -> [TimeConstraint] {
        guard let point = point(of: moment, isNegated: isNegated) else { return [.unknown] }
        
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        let guards = stages.map { map.holding($0, from: point.node, to: point.node) }
        var result = picking(guards, bodies: guards.map { _ in [] }, point: point, isNegated: isNegated)
        for container in containers(of: entity) {
            let holding = held(container, at: point.node)
            result = isNegated ? result.or(holding.negation()) : result.and(holding)
        }
        guard case let .mover(mover) = containment.climb(from: entity, to: nil) else { return [result] }
        
        let isPositioned = !isTimeless(beyond: entity)
        guard isNegated else {
            return [result] + existing(past: mover, at: point.node, missed: .never, isPositioned: isPositioned)
        }
        
        return [result.or(missing(past: mover, at: point.node, isPositioned: isPositioned))]
    }
    
    /// Past the mover, where every place that contains it at `node` exists there: for each stay of a stage of the
    /// mover, the stay is not of the stage or does not hold `node`, or a stage of its place and of each place up that
    /// place's chain to the next mover holds `node`, and so on past that mover. Where no lasting stay holds `node`, a
    /// free mover lies where its position puts it, which is `unknown` where `isPositioned`: a place that may contain
    /// it is not timeless. `missed` is where the chain so far does not hold `node`.
    private func existing(
        past mover: String,
        at node: Int,
        missed: TimeConstraint,
        isPositioned: Bool,
        passed: Set<String> = []
    ) -> [TimeConstraint] {
        guard !passed.contains(mover) else { return [missed.or(.unknown)] }
        
        var constraints: [TimeConstraint] = []
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            let held = stays.whereabouts(of: key, in: map)
            for stay in held where stay.place != mover {
                let apart = missed.or(meaning(stay, of: key, isNegated: true)).or(stay.outside(node))
                for container in [stay.place] + containers(of: stay.place) where !isTimeless(container) {
                    constraints.append(apart.or(self.held(container, at: node)))
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    constraints += existing(
                        past: next,
                        at: node,
                        missed: apart,
                        isPositioned: isPositioned,
                        passed: passed.union([mover])
                    )
                }
            }
            if containment.free.contains(mover), isPositioned {
                let lasting = held.filter(\.isLasting).reduce(missed) { result, stay in
                    result.or(meaning(stay, of: key, isNegated: false).and(stay.inside(node)))
                }
                constraints.append(lasting.or(.unknown))
            }
        }
        
        return constraints
    }
    
    /// Past the mover, where a place that contains it at `node` does not exist there: a stay of a stage of the mover
    /// that is of the stage holds `node`, and a stage of neither its place nor a place up that place's chain to the
    /// next mover holds `node`, or so on past that mover; or, for a free mover, no lasting stay holds `node` and its
    /// position is `unknown` where `isPositioned`.
    private func missing(
        past mover: String,
        at node: Int,
        isPositioned: Bool,
        passed: Set<String> = []
    ) -> TimeConstraint {
        guard !passed.contains(mover) else { return .unknown }
        
        var result = TimeConstraint.never
        for key in map.stages(meant: mover, stage: nil, at: nil) {
            let held = stays.whereabouts(of: key, in: map)
            for stay in held where stay.place != mover {
                var absent = TimeConstraint.never
                for container in [stay.place] + containers(of: stay.place) {
                    absent = absent.or(self.held(container, at: node).negation())
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    let further = passed.union([mover])
                    absent = absent.or(missing(past: next, at: node, isPositioned: isPositioned, passed: further))
                }
                result = result.or(meaning(stay, of: key, isNegated: false).and(stay.inside(node)).and(absent))
            }
            if containment.free.contains(mover), isPositioned {
                let between = held.filter(\.isLasting).reduce(TimeConstraint.unknown) { result, stay in
                    result.and(meaning(stay, of: key, isNegated: true).or(stay.outside(node)))
                }
                result = result.or(between)
            }
        }
        
        return result
    }
    
    /// Past the mover, a stage of each place that contains the intervals' common instants there holds them: for each
    /// stay of a stage of the mover, the stay is not of the stage or misses one of `intervals` (one-dimensional Helly:
    /// intervals share an instant where each two do), or a stage of its place and of each place up that place's chain
    /// to the next mover holds what they share, and so on past that mover. A free position constrains nothing, as a
    /// history may put it somewhere no record names. `missed` is where the intervals so far share no instant.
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
                    constraints.append(apart.or(held(container, over: shared)))
                }
                if case let .mover(next) = containment.climb(from: stay.place, to: nil) {
                    constraints += existing(past: next, sharing: shared, missed: apart, passed: passed.union([mover]))
                }
            }
        }
        
        return constraints
    }
    
    /// Whether every stage of the place holds every instant, so it exists wherever it is.
    private func isTimeless(_ place: String) -> Bool {
        map.stages(meant: place, stage: nil, at: nil).allSatisfy { key in
            map.frames[key].map { $0.start == nil && $0.stop == nil } ?? true
        }
    }
    
    /// Where a stage of the place holds `node`.
    private func held(_ place: String, at node: Int) -> TimeConstraint {
        TimeConstraint(alternatives: map.stages(meant: place, stage: nil, at: nil).map {
            map.holding($0, from: node, to: node)
        })
    }
    
    /// Where a stage of the place holds the instants the intervals share: it starts by the latest start and stops no
    /// earlier than the earliest end, one alternative for each start and end that may be those.
    private func held(_ place: String, over intervals: [StayInterval]) -> TimeConstraint {
        let starts = intervals.compactMap(\.from)
        let endings = intervals.compactMap(\.ending)
        
        return TimeConstraint(alternatives: map.stages(meant: place, stage: nil, at: nil).flatMap { key in
            starts.flatMap { start in
                endings.map { ending in ending.atoms + map.holding(key, from: start, to: ending.node) }
            }
        })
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
    
    /// No history puts a place inside a place it contains (AKASHA-4, Whereabouts in one history): a stay of `entity` at
    /// `place` where `entity` is a place that contains `place` in every history and is not it leaves none. Where a
    /// mover lies between, `WhereaboutsReader.cycles(at:)` reads it.
    private func cycling(_ entity: String, at place: String) -> [TimeConstraint] {
        guard entity != place, case .reached = containment.climb(from: place, to: entity) else { return [] }
        
        return [.never]
    }
    
    /// The stop is that of one stage it may belong to, as `stopping(_:at:as:)` gives each.
    private func stopping(_ entity: String, at event: String) -> TimeConstraint {
        let stages = map.stopStages(of: entity, at: event)
        
        return TimeConstraint(alternatives: stages.map { stopping(entity, at: event, as: $0) })
    }
    
    /// In each branch the later start holds in, personal time at it is the greatest of those at the stops it
    /// continues, grown by as long as `lived` lasts: each stop as read in that branch where the stop's event holds
    /// there, and otherwise as read in the one branch it holds in (AKASHA-9, Stages across branches). `unknown` where
    /// it is not read.
    ///
    /// With d the personal time at the start less that at a stop, and `lived` lasting from l to m, the least d lies
    /// from l to m: every d is at least l, and some d is at most m. That is one link for a single stop, and for several
    /// a link at least l for each and one alternative for each stop, so the constraint holds exactly where the greatest
    /// stop's personal time grown by a length `lived` lasts is the start's.
    private func continuing(
        _ entity: String,
        at event: String,
        from stops: [String],
        lived: Span?
    ) -> [TimeConstraint] {
        guard map.tracksPersonalTime(of: entity) else { return [.unknown] }
        
        let range: DistanceRange
        do {
            range = try lived.map { span throws(TimeOverflow) in try reader.lasting(span) }
                ?? DistanceRange(least: Bound(0), most: Bound(0))
        } catch {
            return [TimeConstraint([.never])]
        }
        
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
    
    /// A reference without `stage` means one of the stages that hold the point, as the history picks, and the entity
    /// out of world time where none does (AKASHA-8, References to an entity). So the proposition holds where some
    /// stage holds the point and the proposition holds in it, and fails where no stage holds it or one does and the
    /// proposition fails in it. `age` and `lived` fail out of world time. `unknown` where this stage cannot state it.
    private func reading(_ proposition: Proposition, isNegated: Bool) -> TimeConstraint {
        switch proposition {
        case let .age(entity, stage, value, at, calendar):
            guard
                map.tracksPersonalTime(of: entity),
                let point = point(of: at, isNegated: isNegated),
                let count = try? reader.ageCount(in: calendar)
            else {
                return .unknown
            }
            
            let stages = map.stages(meant: entity, stage: stage, at: nil)
            var definitions: [TimeAtom] = []
            var bodies: [[TimeAtom]] = []
            for key in stages {
                let aged = aging(key, at: point.node, value, count)
                definitions += aged.definitions
                bodies.append(aged.atoms)
            }
            let picked = picking(
                stages.map { map.holding($0, from: point.node, to: point.node) },
                bodies: bodies,
                point: point,
                isNegated: isNegated
            )
            
            // The bases ages are counted from hold on either side.
            return definitions.isEmpty ? picked : TimeConstraint(definitions).and(picked)
            
        case let .lived(entity, stage, from, to, value):
            guard map.tracksPersonalTime(of: entity) else { return .unknown }
            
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
    
    /// One alternative for each stage the reference may mean: the stage holds the point (`guards`) and the proposition
    /// holds in it (`bodies`). Negated: no stage holds the point, or one does and the proposition fails in it.
    private func picking(
        _ guards: [[TimeAtom]],
        bodies: [[TimeAtom]],
        point: StagePoint,
        isNegated: Bool,
        outside: TimeConstraint? = nil
    ) -> TimeConstraint {
        guard isNegated else {
            return TimeConstraint(alternatives: zip(guards, bodies).map { point.atoms + $0 + $1 })
        }
        
        var result = outside ?? TimeConstraint(alternatives: guards).negation()
        for (holding, body) in zip(guards, bodies) {
            result = result.or(TimeConstraint(holding).and(TimeConstraint(body).negation()))
        }
        
        return result
    }
    
    /// The stage is `value` at `node` as `count` counts it: the node lies from `value` less the first age lengths
    /// after the base up to, not including, one more, and, where the base is the start of a granule holding the
    /// personal origin, not before the origin. `definitions` place the base, and hold whether or not the age does.
    private func aging(
        _ key: StageKey,
        at node: Int,
        _ value: Int,
        _ count: AgeCount
    ) -> (atoms: [TimeAtom], definitions: [TimeAtom]) {
        guard let origin = map.frames[key]?.origin else { return (atoms: [.unknown], definitions: []) }
        
        do {
            guard let distances = try count.distances(at: value) else { return (atoms: [.never], definitions: []) }
            
            let held = try reader.ageBase(of: origin, counted: count)
            let base = held?.start ?? origin
            var atoms: [TimeAtom] = [
                .difference(from: node, to: base, most: Bound(try distances.lowerBound.negated())),
                .difference(from: base, to: node, most: Bound(distances.upperBound, isStrict: true))
            ]
            if held != nil {
                atoms.append(.difference(from: node, to: origin, most: Bound(0)))
            }
            
            return (atoms: atoms, definitions: held?.atoms ?? [])
        } catch {
            return (atoms: [.never], definitions: [])
        }
    }
    
    /// Personal time at `to` less that at `from`, each in a stage holding its point, lasts as long as the span: a
    /// distance where both are read in one stage, and a link of the two stages' origins otherwise. It fails where no
    /// stage holds either point.
    private func living(
        _ entity: String,
        stage: String?,
        from: Int,
        to: Int,
        _ value: Span,
        isNegated: Bool
    ) -> TimeConstraint {
        let range: DistanceRange
        do {
            range = try reader.lasting(value)
        } catch {
            return isNegated ? .unknown : .never
        }
        
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        var guards: [[TimeAtom]] = []
        var bodies: [[TimeAtom]] = []
        for first in stages {
            for second in stages {
                guard let earlier = map.frames[first], let later = map.frames[second] else { continue }
                
                let link = DifferenceLink(
                    from: later.origin,
                    to: to,
                    baseFrom: earlier.origin,
                    baseTo: from,
                    range: range
                )
                guards.append(map.holding(first, from: from, to: from) + map.holding(second, from: to, to: to))
                bodies.append(first == second ? lasting(range, from: from, to: to) : [.link(link)])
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
        )
    }
    
    private func lasting(_ range: DistanceRange, from: Int, to: Int) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        if let most = range.most {
            atoms.append(.difference(from: from, to: to, most: most))
        }
        if let least = range.least {
            guard let value = try? least.value.negated() else { return [.never] }
            
            atoms.append(.difference(from: to, to: from, most: Bound(value, isStrict: least.isStrict)))
        }
        
        return atoms
    }
    
    private func equal(_ first: Int, _ second: Int) -> [TimeAtom] {
        [.difference(from: first, to: second, most: Bound(0)), .difference(from: second, to: first, most: Bound(0))]
    }
}
