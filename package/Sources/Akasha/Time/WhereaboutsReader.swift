//
//  WhereaboutsReader.swift
//  Akasha
//

/// Reads `located` (AKASHA-4, Whereabouts in one history). In the stage the reference means at t, it is:
///
/// - `false` where the reference means no stage, and where the stage `stage` names does not hold t;
/// - `true` where a stay of the stage at a place p contains holds t;
/// - `false` where a stay of the stage at a place q that p does not contain lies nearer to t than the travel time
///   between q and p, or, with no travel time, holds t;
/// - otherwise the stage's position at t (`ChoiceTable`), where no lasting stay of a place holds t: while one holds,
///   the place lies in its place and in no place inside it.
///
/// The stays read are `StayTable.whereabouts(of:in:)`: a place's lasting stays among them.
///
/// Each polarity is written on its own as alternatives that hold wherever it does. Which stage an entry or effect
/// means is read through `StageTimeReader.meaning`, a choice each constraint reads on its own. What a trip may take is
/// fixed across histories, so in one history it is known only in part:
///
/// - a route without `period` may be taken;
/// - a route whose `period` allows an instant inside the trip in this history may be taken, as some history has one;
/// - a route whose `period` allows none in this history, or of which that is not known, may or may not be;
/// - a trip from t to a later stay that a `location` effect with `means` gives has that means where the stage has no
///   other stay, and may have it or none otherwise; a trip from a stay to t has none.
///
/// Failing at every instant of a time `at` is read over a window whose instants are one interval (`StageWindow`).
///
/// The holding side reads the weakest travel time the trip may have and the failing side the strongest. A stage's
/// stays are those of the records holding in the branch read in, and its position is the one the history fixes there
/// (AKASHA-9, What holds in a branch).
struct WhereaboutsReader {
    // MARK: - Property
    private let stays: StayTable
    private let map: StageMap
    private let stageReader: StageTimeReader
    private let containment: PlaceContainment
    private let travel: TravelTime
    private let choices: ChoiceTable
    private let reader: TimeFormReader
    private let table: PointTable
    
    // MARK: - Initializer
    init(
        stays: StayTable,
        map: StageMap,
        stageReader: StageTimeReader,
        containment: PlaceContainment,
        travel: TravelTime,
        choices: ChoiceTable,
        reader: TimeFormReader,
        table: PointTable
    ) {
        self.stays = stays
        self.map = map
        self.stageReader = stageReader
        self.containment = containment
        self.travel = travel
        self.choices = choices
        self.reader = reader
        self.table = table
    }
    
    // MARK: - Public
    /// The constraint `located` makes, or its negation; `.unknown` where it is not read.
    func constraints(
        of entity: String,
        stage: String?,
        place: String,
        at moment: Moment,
        isNegated: Bool
    ) -> [TimeConstraint] {
        if isNegated, case .time = moment {
            guard let window = stageReader.window(of: moment), let run = containment.run(of: place) else {
                return [.unknown]
            }
            
            return failing(entity, stage: stage, place: place, run: run, over: window)
        }
        guard
            let point = stageReader.point(of: moment, isNegated: isNegated),
            let run = containment.run(of: place)
        else {
            return [.unknown]
        }
        
        var anchor: TimePoint?
        if case let .anchor(given) = moment {
            anchor = .event(given.event, given.point == .start ? .start : .end)
        }
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        let guards = stages.map { map.holding($0, from: point.node, to: point.node) }
        var result = TimeConstraint.never
        if isNegated {
            result = TimeConstraint(alternatives: guards).negation()
        }
        for (key, held) in zip(stages, guards) {
            let position = choices.position(of: key, at: anchor)
            let body = isNegated
                ? failing(key, place: place, run: run, at: point.node, position: position)
                : holding(key, place: place, run: run, at: point.node, position: position)
            result = result.or(TimeConstraint(point.atoms + held).and(body))
        }
        
        return [result]
    }
    
    /// Where the stage holds an instant of the event at which `located` of it at `place` is `true`, or, without a
    /// place, any instant of it, as a stage may take part in an event with `others` (AKASHA-2, Truth): the instant and
    /// the position then are the event's presence of the stage (`ChoiceTable`), which a `located` failing over a
    /// window reads too. `.unknown` where the place is not read.
    func present(_ key: StageKey, at event: String, place: String?) -> TimeConstraint {
        let from = table.node(.event(event, .start))
        let to = table.node(.event(event, .end))
        let presence = choices.presence(of: key, at: event)
        let node = presence.instant
        let held = TimeConstraint([
            .difference(from: node, to: from, most: Bound(0)),
            .difference(from: to, to: node, most: Bound(0))
        ] + map.holding(key, from: node, to: node))
        guard let place else { return held }
        guard let run = containment.run(of: place) else { return .unknown }
        
        return held.and(holding(key, place: place, run: run, at: node, position: presence.position))
    }
    
    /// The constraints that end the lasting stays of the places the event moves, in the branch read (`StayTable`): each
    /// that the event gives, and each a `within` gives, ends at the earliest start, at or after its own start, of
    /// another event with a `location` effect for its stage, or else the stage's end, or lasts past every instant where
    /// the stage has none.
    func cuts(at event: String) -> [TimeConstraint] {
        var constraints: [TimeConstraint] = []
        for entity in stays.moved(by: event).sorted(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) {
            for key in map.stages(meant: entity, stage: nil, at: nil) {
                let held = stays(of: key).filter(\.isLasting)
                for stay in held where stay.event == nil || stay.event == event {
                    let moves = held.filter { $0.event != nil && $0.event != stay.event }
                    guard !moves.isEmpty, let ending = stay.ending else { continue }
                    
                    constraints += cuts(of: stay, at: ending, by: moves, key)
                }
            }
        }
        
        return constraints
    }
    
    // MARK: - Private
    /// Where `located` fails at every instant of a window whose instants are one interval (AKASHA-8, Time in
    /// propositions), in each stage the reference may mean there, or where another stage holds the instants: each
    /// stay of the stage at a place `place` contains misses the window, and so does each anchor's point at which a
    /// `located` reads the stage's position, and each instant at which the stage took part in an event where it did,
    /// or it fails there. At any other instant the position is free, so it may lie elsewhere.
    private func failing(
        _ entity: String,
        stage: String?,
        place: String,
        run: ClosedRange<Int>,
        over window: StageWindow
    ) -> [TimeConstraint] {
        var constraints = [TimeConstraint(window.definitions)]
        for reading in stageReader.readings(of: entity, stage: stage, in: window) {
            for stay in stays(of: reading.key) where containment.contains(place, stay.place) {
                let missed = misses(reading.window, stay).or(meaning(stay, reading.key, isNegated: true))
                constraints.append(missed.or(reading.others))
            }
            for anchor in choices.anchors(of: reading.key) {
                let node = table.node(anchor)
                let position = choices.position(of: reading.key, at: anchor)
                let missed = reading.window.misses(from: node, to: node)
                    .or(failing(reading.key, place: place, run: run, at: node, position: position))
                constraints.append(missed.or(reading.others))
            }
            for presence in choices.presences(of: reading.key) {
                let node = presence.instant
                let missed = reading.window.misses(from: node, to: node)
                    .or(failing(reading.key, place: place, run: run, at: node, position: presence.position))
                constraints.append(missed.or(reading.others))
            }
        }
        
        return constraints
    }
    
    /// Where `located` holds in the stage at `node`: a stay at a place `place` contains holds it, or no stay elsewhere
    /// is too near, with no explained move between, and the position is there; and the stage is there at each instant
    /// at which it took part in an event that `node` is (`agreeing`).
    private func holding(
        _ key: StageKey,
        place: String,
        run: ClosedRange<Int>,
        at node: Int,
        position: Int
    ) -> TimeConstraint {
        var present = TimeConstraint.never
        var unrefuted = TimeConstraint.always
        for stay in stays(of: key) {
            if containment.contains(place, stay.place) {
                present = present.or(meaning(stay, key, isNegated: false).and(stay.inside(node)))
            } else {
                let clear = nearness(of: stay, key, to: place, at: node, isNegated: true)
                    .or(crossing(stay, key, at: node, isNegated: false))
                unrefuted = unrefuted.and(meaning(stay, key, isNegated: true).or(clear))
            }
        }
        // While a lasting stay holds, the place lies there and its position is not read.
        for stay in stays(of: key) where stay.isLasting {
            unrefuted = unrefuted.and(meaning(stay, key, isNegated: true).or(stay.outside(node)))
        }
        
        return present.or(unrefuted.and(choices.position(position, in: run, isNegated: false)))
            .and(agreeing(key, run: run, at: node, isNegated: false))
    }
    
    /// Where `located` fails in the stage at `node`: no stay at a place `place` contains holds it, and a stay elsewhere
    /// is too near, with no explained move between, or the position is not there; and the stage is not there at each
    /// instant at which it took part in an event that `node` is (`agreeing`).
    private func failing(
        _ key: StageKey,
        place: String,
        run: ClosedRange<Int>,
        at node: Int,
        position: Int
    ) -> TimeConstraint {
        var absent = TimeConstraint.always
        var refuted = TimeConstraint.never
        for stay in stays(of: key) {
            if containment.contains(place, stay.place) {
                let other = meaning(stay, key, isNegated: true)
                absent = absent.and(other.or(stay.outside(node)))
            } else {
                let near = nearness(of: stay, key, to: place, at: node, isNegated: false)
                    .and(crossing(stay, key, at: node, isNegated: true))
                refuted = refuted.or(meaning(stay, key, isNegated: false).and(near))
                if stay.isLasting {
                    refuted = refuted.or(meaning(stay, key, isNegated: false).and(stay.inside(node)))
                }
            }
        }
        
        return absent.and(refuted.or(choices.position(position, in: run, isNegated: true)))
            .and(agreeing(key, run: run, at: node, isNegated: true))
    }
    
    /// Where each instant at which the stage took part in an event and was there (`ChoiceTable`) is another than
    /// `node`, or the position then is one of the places numbered `run`; negated, is not. A history fixes one position
    /// at an instant, so a reading at `node` reads the one such an instant fixes.
    private func agreeing(_ key: StageKey, run: ClosedRange<Int>, at node: Int, isNegated: Bool) -> TimeConstraint {
        var result = TimeConstraint.always
        for presence in choices.presences(of: key) {
            let other = TimeConstraint(alternatives: [
                [.difference(from: node, to: presence.instant, most: Bound(0, isStrict: true))],
                [.difference(from: presence.instant, to: node, most: Bound(0, isStrict: true))]
            ])
            result = result.and(other.or(choices.position(presence.position, in: run, isNegated: isNegated)))
        }
        
        return result
    }
    
    /// Where an explained move of the stage lies between the stay and `node` (AKASHA-4, Whereabouts in one history):
    /// the stay is before the move and `node` no earlier than its end, or the stay is after it and `node` no later
    /// than its start. Negated, where none does.
    private func crossing(_ stay: Whereabout, _ key: StageKey, at node: Int, isNegated: Bool) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for move in stays(of: key) where move.isExplained {
            guard let event = move.event else { continue }
            
            let start = table.node(.event(event, .start))
            let end = table.node(.event(event, .end))
            let isOwn = stay.event == move.event && stay.isLocation
            let isParticipant = stay.event == move.event && !stay.isLocation
            let before = isOwn ? .never : isParticipant ? .always : stay.ended(by: start)
            let after = isOwn ? .always : stay.started(from: end)
            let later = TimeConstraint([.difference(from: node, to: end, most: Bound(0))])
            let earlier = TimeConstraint([.difference(from: start, to: node, most: Bound(0))])
            let crossed = before.and(later).or(after.and(earlier))
            result = isNegated
                ? result.and(meaning(move, key, isNegated: true).or(crossed.negation()))
                : result.or(meaning(move, key, isNegated: false).and(crossed))
        }
        
        return result
    }
    
    /// The lasting stay ends at the start of one of the moves that may end it, at or after its own start, or, with no
    /// such move, at the stage's end or past every instant; and it ends at or before the start of each move at or after
    /// its own start.
    private func cuts(
        of stay: Whereabout,
        at ending: StayEnding,
        by moves: [Whereabout],
        _ key: StageKey
    ) -> [TimeConstraint] {
        var earliest = TimeConstraint.never
        var constraints: [TimeConstraint] = []
        for move in moves {
            guard let event = move.event else { continue }
            
            let start = table.node(.event(event, .start))
            let started = stay.from.map { [TimeAtom.difference(from: start, to: $0, most: Bound(0))] } ?? []
            let at = TimeConstraint(ending.atoms + [
                .difference(from: start, to: ending.node, most: Bound(0)),
                .difference(from: ending.node, to: start, most: Bound(0))
            ] + started)
            earliest = earliest.or(at.and(meaning(move, key, isNegated: false)))
            let before = stay.from.map {
                TimeConstraint([.difference(from: $0, to: start, most: Bound(0, isStrict: true))])
            } ?? .never
            let bounded = TimeConstraint(ending.atoms + [.difference(from: start, to: ending.node, most: Bound(0))])
            constraints.append(meaning(move, key, isNegated: true).or(before).or(bounded))
        }
        if let isCut = stay.isCut {
            earliest = earliest.or(ChoiceTable.truth(of: isCut, isNegated: true))
        } else if let stop = map.frame(of: key, in: map.branch)?.stop {
            earliest = earliest.or(TimeConstraint([
                .difference(from: stop, to: ending.node, most: Bound(0)),
                .difference(from: ending.node, to: stop, most: Bound(0))
            ]))
        }
        
        return [earliest] + constraints
    }
    
    private func stays(of key: StageKey) -> [Whereabout] {
        stays.whereabouts(of: key, in: map)
    }
    
    /// Where the stay is of the stage: the reference of its entry or effect means it, over the stay or, for a lasting
    /// stay, at its event's end. A lasting stay `within` gives is of its stage.
    private func meaning(_ stay: Whereabout, _ key: StageKey, isNegated: Bool) -> TimeConstraint {
        guard let event = stay.event else { return isNegated ? .never : .always }
        
        let end = table.node(.event(event, .end))
        
        return stageReader.meaning(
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
    
    /// Where no instant of the window lies in the stay.
    private func misses(_ window: StageWindow, _ stay: Whereabout) -> TimeConstraint {
        if let from = stay.from, let to = stay.to, stay.isCut == nil {
            return window.misses(from: from, to: to)
        }
        
        var result = window.emptiness()
        if let from = stay.from {
            result = result.or(window.precedes(PersonalPoint(node: from, origin: window.origin), isStrict: true))
        }
        if let ending = stay.ending {
            let follows = window.follows(PersonalPoint(node: ending.node, origin: window.origin), isStrict: true)
            result = result.or(TimeConstraint(ending.atoms).and(follows))
        }
        
        return result
    }
    
    /// Where `node` lies nearer to the stay than the travel time between its place and `place`; negated, where it does
    /// not. One alternative inside the stay, and on each side of it one for each way the routes' periods may stand.
    /// Where the travel times the trip may have give more than one reach, the instants between the least and the
    /// greatest are `unknown`. `unknown` where the routes are too many or their numbers leave `Int`'s range.
    private func nearness(
        of stay: Whereabout,
        _ key: StageKey,
        to place: String,
        at node: Int,
        isNegated: Bool
    ) -> TimeConstraint {
        guard !travel.isNested(stay.place, place) else { return isNegated ? .always : .never }
        
        let serving = travel.serving(stay.place, place)
        let fixed = serving.filter { travel.routes[$0].period == nil }
        let periodic = serving.filter { travel.routes[$0].period != nil }
        guard periodic.count <= 6 else { return .unknown }
        
        let byMeans: [String?] = stay.means.map { stays(of: key).count == 1 ? [$0] : [nil, $0] } ?? [nil]
        var alternatives: [[TimeAtom]] = []
        do {
            // Inside the stay no trip lies between, so no period decides a route there.
            let anyRoutes = TripRoutes(atoms: [], taken: fixed, undecided: periodic)
            let inside = try reach(stay.place, place, routes: anyRoutes, means: [nil] + byMeans)
            let isNear = (surely: inside.weakest.isSatisfiable, maybe: inside.strongest.isSatisfiable)
            if isNegated ? !isNear.maybe : isNear.surely {
                alternatives += stay.inside(node).alternatives
            } else if isNear.surely != isNear.maybe {
                alternatives += stay.inside(node).alternatives.map { $0 + [.unknown] }
            }
            var sides: [TripSide] = []
            if let ending = stay.ending {
                sides.append(TripSide(leave: ending.node, arrive: node, means: [nil], atoms: ending.atoms))
            }
            if let from = stay.from {
                sides.append(TripSide(leave: node, arrive: from, means: byMeans, atoms: []))
            }
            for side in sides {
                guard let ways = try tripRoutes(periodic, leave: side.leave, arrive: side.arrive) else {
                    return .unknown
                }
                
                for way in ways {
                    let routes = TripRoutes(atoms: way.atoms, taken: fixed + way.taken, undecided: way.undecided)
                    let bounds = try reach(stay.place, place, routes: routes, means: side.means)
                    let after = TimeAtom.difference(from: side.arrive, to: side.leave, most: Bound(0, isStrict: true))
                    let exact = isNegated ? bounds.strongest : bounds.weakest
                    let surely = distance(from: side.leave, to: side.arrive, within: exact, isNegated: isNegated)
                    alternatives.append(side.atoms + [after] + way.atoms + surely)
                    if bounds.weakest != bounds.strongest {
                        let loose = isNegated ? bounds.weakest : bounds.strongest
                        let gap = distance(from: side.leave, to: side.arrive, within: loose, isNegated: isNegated)
                        alternatives.append(side.atoms + [after] + way.atoms + gap + [.unknown])
                    }
                }
            }
        } catch {
            return .unknown
        }
        guard alternatives.count <= 64 else { return .unknown }
        
        return TimeConstraint(alternatives: alternatives)
    }
    
    /// `arrive` lies within `reach` of `leave`; negated, beyond it.
    private func distance(from leave: Int, to arrive: Int, within reach: Bound, isNegated: Bool) -> [TimeAtom] {
        let within = TimeAtom.difference(from: leave, to: arrive, most: reach)
        
        return isNegated ? within.negation() : [within]
    }
    
    /// For each periodic route, either an instant its period allows lies inside the trip, and the trip may take it, or
    /// none does, and it may not, or that is not known, and it may or may not: one way for each choice.
    private func tripRoutes(_ periodic: [Int], leave: Int, arrive: Int) throws(TimeOverflow) -> [TripRoutes]? {
        var ways = [TripRoutes(atoms: [], taken: [], undecided: [])]
        for index in periodic {
            guard let period = travel.routes[index].period else { continue }
            
            let allowed = allowing(period, after: leave, before: arrive)
            let barred = try barring(period, after: leave, before: arrive)?.alternatives ?? [[]]
            ways = ways.flatMap { way in
                [TripRoutes(atoms: way.atoms + allowed, taken: way.taken + [index], undecided: way.undecided)]
                    + barred.map { atoms in
                        TripRoutes(atoms: way.atoms + atoms, taken: way.taken, undecided: way.undecided + [index])
                    }
            }
            guard ways.count <= 64 else { return nil }
        }
        
        return ways
    }
    
    /// The weakest and the strongest reach over the route sets and means the trip may have. A reach is the distance
    /// up to which a point is nearer than the travel time: `Bound(0)` where there is none, so only the stay's own
    /// instants are, and none where the travel time is 0.
    private func reach(
        _ place: String,
        _ other: String,
        routes: TripRoutes,
        means: [String?]
    ) throws(TimeOverflow) -> (weakest: Bound, strongest: Bound) {
        var weakest = Bound(0)
        var strongest = Bound(0)
        var isFirst = true
        for choice in travel.choices(of: routes, means: means) {
            let time = try travel.time(between: place, and: other, taking: choice.taken, means: choice.means)
            let reach = travel.reach(of: time)
            weakest = isFirst || reach.isTighter(than: weakest) ? reach : weakest
            strongest = isFirst || strongest.isTighter(than: reach) ? reach : strongest
            isFirst = false
        }
        
        return (weakest: weakest, strongest: strongest)
    }
    
    /// An instant the period allows lies after `leave` and before `arrive`: a node of its own placed there.
    private func allowing(_ period: Time, after leave: Int, before arrive: Int) -> [TimeAtom] {
        let node = table.makeNode()
        
        return reader.windows(of: period, for: node).flatMap { $0.membership(of: node) } + [
            .difference(from: node, to: leave, most: Bound(0, isStrict: true)),
            .difference(from: arrive, to: node, most: Bound(0, isStrict: true))
        ]
    }
    
    /// No instant the period allows lies after `leave` and before `arrive`: the trip is empty, it arrives by a
    /// window's start, it leaves at or after a window's end, or the windows leave no instant. `nil` where that is not
    /// known, for a window with conditions or exclusions.
    private func barring(_ period: Time, after leave: Int, before arrive: Int) throws(TimeOverflow) -> TimeConstraint? {
        let windows = reader.windows(of: period, for: table.makeNode())
        guard windows.allSatisfy({ $0.isComplementable && $0.conditions.isEmpty && $0.exclusions.isEmpty }) else {
            return nil
        }
        
        let lowers = windows.compactMap(\.lower)
        let uppers = windows.compactMap(\.upper)
        var ways: [[TimeAtom]] = [[.difference(from: leave, to: arrive, most: Bound(0))]]
        for lower in lowers {
            ways.append([.difference(from: lower.node, to: arrive, most: Bound(lower.offset))])
        }
        for upper in uppers {
            ways.append([.difference(from: leave, to: upper.node, most: Bound(try upper.offset.negated()))])
        }
        for lower in lowers {
            for upper in uppers {
                let gap = try lower.offset.subtracting(upper.offset)
                let isClosed = lower.isInclusive && upper.isInclusive
                ways.append([.difference(from: lower.node, to: upper.node, most: Bound(gap, isStrict: isClosed))])
            }
        }
        let definitions = windows.flatMap(\.definitions)
        
        return TimeConstraint(alternatives: ways.map { definitions + $0 })
    }
}
