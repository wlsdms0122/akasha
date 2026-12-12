//
//  TravelCheck.swift
//  Akasha
//

/// The `travel` check, run in each branch. A pair is reported where it fails in every history. The bounds `History`
/// gives decide a pair where they can: it fails in every history where neither place may contain the other over the
/// two stays (`WindowContainmentReader`), no move may lie between and every time between is less than the weakest
/// travel time, and it is fine in some where some time between is past the strongest. The rest are searched over the
/// histories (`Supervaluation.outcome(ofPassing:of:in:adding:)`). Only stays that mean their stage alone are compared.
struct TravelCheck {
    // MARK: - Property
    /// The check's name, which its reasons write in `check`.
    static let name = "travel"
    /// What a failing pair is, and what each field of its reason holds, as help gives them.
    static let summary = "two stays of one stage at places neither of which contains the other, with less time "
        + "between them than the trip between them takes and no explained move between them"
    static let fields = [
        "entity: the entity",
        "stays: the records that give the two stays: an event, or, for a lasting stay a place's within gives, the "
            + "place",
        "gap: the most time between the two stays, a <bound>",
        "needed: the least travel time the trip may have, in granules of the reference calendar's last unit, 0 where "
            + "there is none",
        "route: the least id of the routes that give that travel time, null where there is none"
    ]
    
    private let history: History
    /// The truth of propositions over the same histories, made where a pair is searched.
    private let supervaluation: () -> Supervaluation
    /// What the histories meet beside the records' constraints.
    private let added: [TimeConstraint]
    
    // MARK: - Initializer
    init(history: History, supervaluation: @escaping () -> Supervaluation, adding added: [TimeConstraint] = []) {
        self.history = history
        self.supervaluation = supervaluation
        self.added = added
    }
    
    // MARK: - Public
    func reasons() -> [CheckReason] {
        let map = history.map
        var reasons: [CheckReason] = []
        var searched: [(pair: StayPair, key: StageKey, map: StageMap)] = []
        for branch in map.branches {
            let branchMap = map.reading(in: branch)
            for entity in history.stays.entities {
                for key in branchMap.stages(meant: entity, stage: nil, at: nil) {
                    for pair in pairs(of: key, in: branchMap) {
                        let decided = bounded(pair, of: key, in: branchMap)
                        if let reason = decided.reason {
                            reasons.append(reason)
                        } else if !decided.isDecided {
                            searched.append((pair: pair, key: key, map: branchMap))
                        }
                    }
                }
            }
        }
        guard !searched.isEmpty else { return reasons }
        
        let supervaluation = supervaluation()
        for (pair, key, map) in searched {
            let outcome = supervaluation.outcome(ofPassing: pair.stays, of: key, in: map.branch, adding: added)
            if outcome == .empty, let reason = reason(pair, in: map) {
                reasons.append(reason)
            }
        }
        
        return reasons
    }
    
    // MARK: - Private
    /// Each pair of the stage's stays that mean it alone in the branch, with the stage's other stays.
    private func pairs(of key: StageKey, in map: StageMap) -> [StayPair] {
        let stays = history.stays.whereabouts(of: key, in: map)
        let fixed = stays.indices.filter { index in stages(of: stays[index], in: map) == [key] }
        var pairs: [StayPair] = []
        for (position, first) in fixed.enumerated() {
            for second in fixed[(position + 1)...] {
                let others = stays.indices.filter { $0 != first && $0 != second }.map { stays[$0] }
                pairs.append(StayPair(first: stays[first], second: stays[second], others: others))
            }
        }
        
        return pairs
    }
    
    /// The pair as far as the bounds decide it: decided with the reason it fails with in every history, or with none
    /// where it is fine in some or a limit stops the reading; not decided otherwise.
    private func bounded(
        _ pair: StayPair,
        of key: StageKey,
        in map: StageMap
    ) -> (isDecided: Bool, reason: CheckReason?) {
        let undecided: (isDecided: Bool, reason: CheckReason?) = (isDecided: false, reason: nil)
        let fine: (isDecided: Bool, reason: CheckReason?) = (isDecided: true, reason: nil)
        let (first, second) = (pair.first, pair.second)
        guard first.place != second.place else { return fine }
        guard let sets = windowContainers(pair, in: map) else { return undecided }
        guard !sets.leaving.sure.contains(second.place), !sets.arriving.sure.contains(first.place) else { return fine }
        guard !sets.leaving.maybe.contains(second.place), !sets.arriving.maybe.contains(first.place) else {
            return undecided
        }
        
        let gap = gap(pair)
        guard let read = times(of: pair, within: sets, in: map) else { return fine }
        guard let times = read else { return undecided }
        guard !times.strongest.isTighter(than: gap) else { return fine }
        guard
            let gap,
            !times.weakest.reach.isTighter(than: gap),
            !history.stays.whereabouts(of: key, in: map).contains(where: { stay in
                stay.isExplained && stay.mayLie(between: pair.stays, in: history)
            })
        else {
            return undecided
        }
        
        return (isDecided: true, reason: reason(pair, gap: gap, weakest: times.weakest, branch: map.branch))
    }
    
    /// The reason of a pair the search finds failing in every history, its travel time read from the routes that may
    /// serve the trip as the places' containers over the two stays give them, or over all time where those are not
    /// read; `nil` where its time between is unbounded or a limit stops the reading.
    private func reason(_ pair: StayPair, in map: StageMap) -> CheckReason? {
        let reader = WindowContainmentReader(history: history, map: map)
        let sets = windowContainers(pair, in: map)
            ?? TripContainers(
                leaving: reader.containers(of: pair.first.place),
                arriving: reader.containers(of: pair.second.place)
            )
        guard let gap = gap(pair), let read = times(of: pair, within: sets, in: map), let times = read else {
            return nil
        }
        
        return reason(pair, gap: gap, weakest: times.weakest, branch: map.branch)
    }
    
    /// The reason the pair fails with: `gap` the most time between, and the weakest travel time and its route.
    private func reason(
        _ pair: StayPair,
        gap: Bound,
        weakest: (reach: Bound, time: Bound?, route: String?),
        branch: String?
    ) -> CheckReason {
        let sources = [pair.first.source, pair.second.source].sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        let bound = [
            JSONMember(name: "value", value: JSONValue(gap.value)),
            JSONMember(name: "strict", value: .bool(gap.isStrict))
        ]
        
        return CheckReason(check: Self.name, branch: branch, fields: [
            JSONMember(name: "entity", value: .string(pair.first.entity)),
            JSONMember(name: "stays", value: .array(sources.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: bound))),
            JSONMember(name: "needed", value: JSONValue(weakest.time?.value ?? 0)),
            JSONMember(name: "route", value: JSONValue(weakest.route))
        ])
    }
    
    /// The weakest travel time over the route sets and means the trip may have, as the places' containers `sets` give
    /// the routes, with its reach and the least id of the routes that give it, and the strongest reach; `nil` where a
    /// limit stops the reading, and `.some(nil)` where a route's numbers leave `Int`'s range.
    private func times(
        of pair: StayPair,
        within sets: TripContainers,
        in map: StageMap
    ) -> (weakest: (reach: Bound, time: Bound?, route: String?), strongest: Bound)?? {
        let travel = history.travel.reading(in: map.branch)
        let means = means(pair)
        let routes = tripRoutes(sets, pair, means: means, travel: travel)
        let periodic = routes.undecided.filter { travel.routes[$0].period != nil }
        guard ResourceLimits.current.allows(periodic.count, within: .periodicRoutes) else { return nil }
        
        var weakest: (reach: Bound, time: Bound?, route: String?)?
        var strongest: Bound?
        do {
            for choice in travel.choices(of: routes, means: means) {
                let time = try travel.time(taking: choice.taken, means: choice.means)
                let reach = travel.reach(of: time)
                let route = try travel.route(taking: choice.taken, means: choice.means)
                if strongest.map({ $0.isTighter(than: reach) }) ?? true {
                    strongest = reach
                }
                if let kept = weakest {
                    let isTie = reach == kept.reach && route.map { id in
                        kept.route.map { id.utf8.lexicographicallyPrecedes($0.utf8) } ?? false
                    } ?? false
                    guard reach.isTighter(than: kept.reach) || isTie else { continue }
                }
                weakest = (reach: reach, time: time, route: route)
            }
        } catch {
            return .some(nil)
        }
        guard let weakest, let strongest else { return .some(nil) }
        
        return (weakest: weakest, strongest: strongest)
    }
    
    /// The places that contain each stay's place over the two stays (`WindowContainmentReader`); `nil` where what
    /// contains either is not read.
    private func windowContainers(
        _ pair: StayPair,
        in map: StageMap
    ) -> TripContainers? {
        let reader = WindowContainmentReader(history: history, map: map)
        let froms = [pair.first.from, pair.second.from]
        let tos = [pair.first.to, pair.second.to]
        guard
            let leaving = reader.containers(of: pair.first.place, from: froms, to: tos),
            let arriving = reader.containers(of: pair.second.place, from: froms, to: tos)
        else {
            return nil
        }
        
        return TripContainers(leaving: leaving, arriving: arriving)
    }
    
    /// The routes the trip between the two may take: those that serve it in every history taken, a route with a period
    /// undecided, and of those that serve it in some, general or by one of `means`, the fastest
    /// (`TravelTime.fastest`) undecided, as the places' containers `sets` give them.
    private func tripRoutes(
        _ sets: TripContainers,
        _ pair: StayPair,
        means: [String?],
        travel: TravelTime
    ) -> TripRoutes {
        let (first, second) = (pair.first, pair.second)
        func serves(_ index: Int, _ one: Set<String>, _ other: Set<String>) -> Bool {
            let ends = travel.routes[index].places
            
            return one.contains(ends[0]) && other.contains(ends[1]) || one.contains(ends[1]) && other.contains(ends[0])
        }
        let maybe = (one: sets.leaving.maybe.union([first.place]), other: sets.arriving.maybe.union([second.place]))
        let sure = (one: sets.leaving.sure.union([first.place]), other: sets.arriving.sure.union([second.place]))
        let serving = travel.routes.indices.filter { index in
            travel.routes[index].holds(in: travel.branch) && serves(index, maybe.one, maybe.other)
        }
        let taken = serving.filter { travel.routes[$0].period == nil && serves($0, sure.one, sure.other) }
        let periodic = serving.filter { travel.routes[$0].period != nil }
        let unsure = serving.filter { index in
            let route = travel.routes[index]
            
            return route.period == nil && !taken.contains(index) && (route.means == nil || means.contains(route.means))
        }
        
        return TripRoutes(atoms: [], taken: taken, undecided: periodic + travel.fastest(of: unsure))
    }
    
    /// The stages the stay's reference may mean in the map's branch: those it may mean that may hold it in some
    /// history. A lasting stay is read at the end of the event that gives it, and the one a `within` gives is of its
    /// stage alone.
    private func stages(of stay: Whereabout, in map: StageMap) -> [StageKey] {
        guard let event = stay.event else { return stay.key.map { [$0] } ?? [] }
        
        let end = history.node(of: .event(event, .end))
        let from = stay.isLasting ? end : stay.from
        let to = stay.isLasting ? end : stay.to
        
        return map.stages(meant: stay.entity, stage: stay.stage, at: event).filter { key in
            guard let frame = map.frame(of: key, in: map.branch) else { return false }
            
            let isStarted = frame.start.map { mayPrecede($0, from) } ?? true
            let isUnstopped = frame.stop.map { mayPrecede(to, $0) } ?? true
            
            return isStarted && isUnstopped
        }
    }
    
    /// The most time between the two stays over the histories, as a length's `most`; `nil` where it is unbounded. A
    /// stay with no end is never before the other, and one with no start never after it.
    private func gap(_ pair: StayPair) -> Bound? {
        var most = Bound(0)
        for (earlier, later) in [(pair.first, pair.second), (pair.second, pair.first)] {
            guard let to = earlier.to, let from = later.from else { continue }
            guard let bound = history.distance(fromNode: to, toNode: from)?.most else { return nil }
            
            if most.isTighter(than: bound) {
                most = bound
            }
        }
        
        return most
    }
    
    /// The means the trip between the two may have: where one stay ends by the other's start in every history, the
    /// later's `means` where none of the stage's other stays may lie between and none where the later has none;
    /// otherwise none or the `means` of either.
    private func means(_ pair: StayPair) -> [String?] {
        var order: (earlier: Whereabout, later: Whereabout)?
        if isEnded(pair.first) && mustPrecede(pair.first.to, pair.second.from) {
            order = (earlier: pair.first, later: pair.second)
        } else if isEnded(pair.second) && mustPrecede(pair.second.to, pair.first.from) {
            order = (earlier: pair.second, later: pair.first)
        }
        guard let order else {
            var means: [String?] = [nil]
            for byMeans in [pair.first.means, pair.second.means] where byMeans != nil && !means.contains(byMeans) {
                means.append(byMeans)
            }
            
            return means
        }
        guard let means = order.later.means else { return [nil] }
        
        let isAlone = pair.others.allSatisfy { other in
            !mayPrecede(order.earlier.to, other.from) || !mayPrecede(other.to, order.later.from)
        }
        
        return isAlone ? [means] : [nil, means]
    }
    
    /// Whether the stay ends in every history: a lasting stay with a truth node of whether it ends where that node is
    /// true in every history.
    private func isEnded(_ stay: Whereabout) -> Bool {
        guard let isCut = stay.isCut else { return stay.to != nil }
        guard let least = history.distance(fromNode: 0, toNode: isCut)?.least else { return false }
        
        return least.value > 0 || least.value == 0 && least.isStrict
    }
    
    /// Whether `to` may lie no earlier than `from` in some history; never where `from` is the end of a stay that lasts
    /// past every instant or `to` the start of one that begins before every instant.
    private func mayPrecede(_ from: Int?, _ to: Int?) -> Bool {
        guard let from, let to else { return false }
        
        return history.mayPrecede(from, to)
    }
    
    /// Whether `to` lies no earlier than `from` in every history.
    private func mustPrecede(_ from: Int?, _ to: Int?) -> Bool {
        guard let from, let to else { return false }
        
        return history.mustPrecede(from, to)
    }
}
