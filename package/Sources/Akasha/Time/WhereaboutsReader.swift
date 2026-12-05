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
/// - otherwise the stage's position at t (`ChoiceTable`).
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
                let missed = reading.window.misses(from: stay.from, to: stay.to)
                    .or(meaning(stay, reading.key, isNegated: true))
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
                present = present.or(meaning(stay, key, isNegated: false).and(TimeConstraint(inside(stay, node))))
            } else {
                let clear = nearness(of: stay, key, to: place, at: node, isNegated: true)
                    .or(crossing(stay, key, at: node, isNegated: false))
                unrefuted = unrefuted.and(meaning(stay, key, isNegated: true).or(clear))
            }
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
                absent = absent.and(other.or(TimeConstraint(alternatives: outside(stay, node))))
            } else {
                let near = nearness(of: stay, key, to: place, at: node, isNegated: false)
                    .and(crossing(stay, key, at: node, isNegated: true))
                refuted = refuted.or(meaning(stay, key, isNegated: false).and(near))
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
    private func crossing(_ stay: Stay, _ key: StageKey, at node: Int, isNegated: Bool) -> TimeConstraint {
        var result = isNegated ? TimeConstraint.always : .never
        for move in stays(of: key) where move.isExplained {
            let start = table.node(.event(move.event, .start))
            let isOwn = stay.event == move.event && stay.isLocation
            let isParticipant = stay.event == move.event && !stay.isLocation
            let before: [[TimeAtom]] = isOwn ? [] : isParticipant ? [[]] : [[
                .difference(from: start, to: stay.to, most: Bound(0))
            ]]
            let after: [[TimeAtom]] = isOwn ? [[]] : [[.difference(from: stay.from, to: move.to, most: Bound(0))]]
            let later = TimeConstraint([.difference(from: node, to: move.to, most: Bound(0))])
            let earlier = TimeConstraint([.difference(from: start, to: node, most: Bound(0))])
            let crossed = TimeConstraint(alternatives: before).and(later)
                .or(TimeConstraint(alternatives: after).and(earlier))
            result = isNegated
                ? result.and(meaning(move, key, isNegated: true).or(crossed.negation()))
                : result.or(meaning(move, key, isNegated: false).and(crossed))
        }
        
        return result
    }
    
    private func stays(of key: StageKey) -> [Stay] {
        stays.stays(of: key, in: map)
    }
    
    private func meaning(_ stay: Stay, _ key: StageKey, isNegated: Bool) -> TimeConstraint {
        stageReader.meaning(
            key,
            by: stay.entity,
            named: stay.stage,
            at: stay.event,
            from: stay.from,
            to: stay.to,
            isHeld: true,
            isNegated: isNegated
        )
    }
    
    /// Where `node` lies nearer to the stay than the travel time between its place and `place`; negated, where it does
    /// not. One alternative inside the stay, and on each side of it one for each way the routes' periods may stand.
    /// Where the travel times the trip may have give more than one reach, the instants between the least and the
    /// greatest are `unknown`. `unknown` where the routes are too many or their numbers leave `Int`'s range.
    private func nearness(
        of stay: Stay,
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
                alternatives.append(self.inside(stay, node))
            } else if isNear.surely != isNear.maybe {
                alternatives.append(self.inside(stay, node) + [.unknown])
            }
            let sides: [(leave: Int, arrive: Int, means: [String?])] = [
                (leave: stay.to, arrive: node, means: [nil]),
                (leave: node, arrive: stay.from, means: byMeans)
            ]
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
                    alternatives.append([after] + way.atoms + surely)
                    if bounds.weakest != bounds.strongest {
                        let loose = isNegated ? bounds.weakest : bounds.strongest
                        let gap = distance(from: side.leave, to: side.arrive, within: loose, isNegated: isNegated)
                        alternatives.append([after] + way.atoms + gap + [.unknown])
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
    
    private func inside(_ stay: Stay, _ node: Int) -> [TimeAtom] {
        [.difference(from: node, to: stay.from, most: Bound(0)), .difference(from: stay.to, to: node, most: Bound(0))]
    }
    
    private func outside(_ stay: Stay, _ node: Int) -> [[TimeAtom]] {
        [
            [.difference(from: stay.from, to: node, most: Bound(0, isStrict: true))],
            [.difference(from: node, to: stay.to, most: Bound(0, isStrict: true))]
        ]
    }
}
