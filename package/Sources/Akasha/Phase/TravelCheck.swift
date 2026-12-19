//
//  TravelCheck.swift
//  Akasha
//

/// The `travel` check, run in each branch, on the stays that mean their stage alone. A pair is reported where it fails
/// in every history. The bounds `History` gives decide it where they can (`WindowContainmentReader`): it fails where no
/// place may contain the other, no move may lie between and every time between is less than the weakest travel time,
/// and is fine where some is past the strongest. The rest are searched over the histories, where a failing pair's
/// `needed` and `route` are read as well.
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
    /// The truth of propositions over the same histories, made where a pair is searched or a reason's fields read.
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
    /// The reason of each pair that fails in every history.
    func reasons() -> [CheckReason] {
        var made: Supervaluation?
        func supervaluation() -> Supervaluation {
            let supervaluation = made ?? self.supervaluation()
            made = supervaluation
            
            return supervaluation
        }
        
        return failing(isFirstOnly: false, supervaluation).compactMap { pair, key, map in
            reason(pair, of: key, in: map, supervaluation: supervaluation())
        }
    }
    
    /// Whether no pair fails in every history, read without the reasons' fields.
    func passes() -> Bool {
        var made: Supervaluation?
        
        return failing(isFirstOnly: true) {
            let supervaluation = made ?? self.supervaluation()
            made = supervaluation
            
            return supervaluation
        }.isEmpty
    }
    
    // MARK: - Private
    /// The pairs that fail in every history with their stage and branch, those the bounds decide first; the first
    /// alone where `isFirstOnly`.
    private func failing(
        isFirstOnly: Bool,
        _ supervaluation: () -> Supervaluation
    ) -> [(pair: StayPair, key: StageKey, map: StageMap)] {
        let map = history.map
        var failing: [(pair: StayPair, key: StageKey, map: StageMap)] = []
        var searched: [(pair: StayPair, key: StageKey, map: StageMap)] = []
        for branch in map.branches {
            let branchMap = map.reading(in: branch)
            for entity in history.stays.entities {
                for key in branchMap.stages(meant: entity, stage: nil, at: nil) {
                    for pair in pairs(of: key, in: branchMap) {
                        switch bounded(pair, of: key, in: branchMap) {
                        case .fails:
                            failing.append((pair: pair, key: key, map: branchMap))
                            guard !isFirstOnly else { return failing }
                            
                        case .fine:
                            continue
                            
                        case .open:
                            searched.append((pair: pair, key: key, map: branchMap))
                        }
                    }
                }
            }
        }
        for (pair, key, map) in searched {
            let outcome = supervaluation().outcome(ofPassing: pair, of: key, in: map.branch, adding: added)
            guard outcome == .empty, gap(pair) != nil else { continue }
            
            failing.append((pair: pair, key: key, map: map))
            guard !isFirstOnly else { return failing }
        }
        
        return failing
    }
    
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
    
    /// The pair as far as the bounds decide it; `fine` also where a limit stops the reading.
    private func bounded(_ pair: StayPair, of key: StageKey, in map: StageMap) -> PairState {
        let (first, second) = (pair.first, pair.second)
        guard first.place != second.place else { return .fine }
        guard let sets = windowContainers(pair, in: map) else { return .open }
        guard !sets.leaving.sure.contains(second.place), !sets.arriving.sure.contains(first.place) else { return .fine }
        guard !sets.leaving.maybe.contains(second.place), !sets.arriving.maybe.contains(first.place) else {
            return .open
        }
        
        let travel = history.travel.reading(in: map.branch)
        let means = means(pair)
        let routes = tripRoutes(sets, pair, means: means, travel: travel)
        let periodic = routes.undecided.filter { travel.routes[$0].period != nil }
        guard ResourceLimits.current.allows(periodic.count, within: .periodicRoutes) else { return .fine }
        guard let reaches = reaches(of: routes, means: means, travel: travel) else { return .open }
        
        let gap = gap(pair)
        guard !reaches.strongest.isTighter(than: gap) else { return .fine }
        guard
            let gap,
            !reaches.weakest.isTighter(than: gap),
            !history.stays.whereabouts(of: key, in: map).contains(where: { stay in
                stay.isExplained && stay.mayLie(between: pair.stays, in: history)
            })
        else {
            return .open
        }
        
        return .fails
    }
    
    /// The reason of a pair that fails in every history: `gap` the most time between from the bounds, and `needed` and
    /// `route` read over the histories (`fields(of:of:in:supervaluation:)`); `nil` where the time between is unbounded.
    private func reason(
        _ pair: StayPair,
        of key: StageKey,
        in map: StageMap,
        supervaluation: Supervaluation
    ) -> CheckReason? {
        guard let gap = gap(pair) else { return nil }
        
        let fields = fields(of: pair, of: key, in: map, supervaluation: supervaluation)
        let sources = [pair.first.source, pair.second.source].sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        let bound = [
            JSONMember(name: "value", value: JSONValue(gap.value)),
            JSONMember(name: "strict", value: .bool(gap.isStrict))
        ]
        
        return CheckReason(check: Self.name, branch: map.branches == [nil] ? nil : map.branch, fields: [
            JSONMember(name: "entity", value: .string(pair.first.entity)),
            JSONMember(name: "stays", value: .array(sources.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: bound))),
            JSONMember(name: "needed", value: JSONValue(fields.needed?.value ?? 0)),
            JSONMember(name: "route", value: JSONValue(fields.route))
        ])
    }
    
    /// The least travel time a trip between the two may have and the least id of the routes that give it, each `nil`
    /// where there is none. A travel time is one route's least, so the candidates are searched in ascending order, the
    /// first some history has the trip within being the least, and then the routes with it in ascending id order. A
    /// search a limit stops counts as found, so each is then an outer bound and the limit is written.
    private func fields(
        of pair: StayPair,
        of key: StageKey,
        in map: StageMap,
        supervaluation: Supervaluation
    ) -> (needed: Bound?, route: String?) {
        let travel = history.travel.reading(in: map.branch)
        let means = [pair.first.means, pair.second.means]
        let counted = travel.routes.indices.filter { index in
            let route = travel.routes[index]
            
            return route.holds(in: travel.branch) && route.means.map { means.contains($0) } ?? true
        }
        var candidates: [Bound] = []
        for index in counted {
            guard let least = travel.least(ofRoute: index), !candidates.contains(least) else { continue }
            
            candidates.append(least)
        }
        func isCarried(within most: Bound, by route: Int?) -> Bool {
            let outcome = supervaluation.outcome(
                ofCarrying: pair,
                of: key,
                within: most,
                by: route,
                in: map.branch,
                adding: added
            )
            
            return outcome != .empty
        }
        let sorted = candidates.sorted { travel.isBelow($0, $1) }
        guard let needed = sorted.first(where: { isCarried(within: $0, by: nil) }) else {
            return (needed: nil, route: nil)
        }
        
        let route = counted.first { index in
            travel.least(ofRoute: index) == needed && isCarried(within: needed, by: index)
        }
        
        return (needed: needed, route: route.map { travel.ids[$0] })
    }
    
    /// The weakest and the strongest reach over the route sets and means the trip may have; `nil` where a route's
    /// numbers leave `Int`'s range.
    private func reaches(
        of routes: TripRoutes,
        means: [String?],
        travel: TravelTime
    ) -> (weakest: Bound, strongest: Bound)? {
        var weakest: Bound?
        var strongest: Bound?
        do {
            for choice in travel.choices(of: routes, means: means) {
                let reach = travel.reach(of: try travel.time(taking: choice.taken, means: choice.means))
                if strongest.map({ $0.isTighter(than: reach) }) ?? true {
                    strongest = reach
                }
                if weakest.map({ reach.isTighter(than: $0) }) ?? true {
                    weakest = reach
                }
            }
        } catch {
            return nil
        }
        guard let weakest, let strongest else { return nil }
        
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
        
        return TripRoutes(condition: .always, taken: taken, undecided: periodic + travel.fastest(of: unsure))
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
