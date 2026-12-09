//
//  TravelCheck.swift
//  Akasha
//

/// The `travel` check, run in each branch. A pair is reported where it fails in every history. The bounds `History`
/// gives may be looser than the histories, so each condition is read the way that refuses no world with a history in
/// which the pair is fine: a pair is compared only where neither place may contain the other over the two stays
/// (`TripContainers`) and each stay may mean its stage alone, and its travel time is the weakest over the routes and
/// means the trip may have.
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
    
    // MARK: - Initializer
    init(history: History) {
        self.history = history
    }
    
    // MARK: - Public
    func reasons() -> [CheckReason] {
        let map = history.map
        let isBranched = map.branches != [nil]
        var reasons: [CheckReason] = []
        for branch in map.branches {
            let branchMap = map.reading(in: branch)
            for entity in history.stays.entities {
                for key in branchMap.stages(meant: entity, stage: nil, at: nil) {
                    reasons += self.reasons(of: key, in: branchMap, branch: isBranched ? branch : nil)
                }
            }
        }
        
        return reasons
    }
    
    // MARK: - Private
    private func reasons(of key: StageKey, in map: StageMap, branch: String?) -> [CheckReason] {
        let stays = history.stays.whereabouts(of: key, in: map)
        let fixed = stays.indices.filter { index in stages(of: stays[index], in: map) == [key] }
        var reasons: [CheckReason] = []
        for (position, first) in fixed.enumerated() {
            for second in fixed[(position + 1)...] {
                let pair = (first: stays[first], second: stays[second])
                let others = stays.indices.filter { $0 != first && $0 != second }.map { stays[$0] }
                let moves = stays.filter(\.isExplained)
                if let reason = reason(pair, others: others, moves: moves, in: map, branch: branch) {
                    reasons.append(reason)
                }
            }
        }
        
        return reasons
    }
    
    /// The reason the pair fails with in every history; `nil` where it may not.
    private func reason(
        _ pair: (first: Whereabout, second: Whereabout),
        others: [Whereabout],
        moves: [Whereabout],
        in map: StageMap,
        branch: String?
    ) -> CheckReason? {
        let travel = history.travel.reading(in: branch)
        let (first, second) = pair
        guard
            let routes = tripRoutes(pair, travel: travel, in: map),
            !moves.contains(where: { mayLie(between: pair, $0) }),
            let gap = gap(pair)
        else {
            return nil
        }
        
        let periodic = routes.undecided.filter { travel.routes[$0].period != nil }
        let limits = ResourceLimits.current
        guard limits.allows(periodic.count, within: .periodicRoutes) else { return nil }
        
        var weakest: (reach: Bound, time: Bound?, route: String?)?
        do {
            for choice in travel.choices(of: routes, means: means(pair, others: others)) {
                let time = try travel.time(taking: choice.taken, means: choice.means)
                let reach = travel.reach(of: time)
                guard weakest.map({ reach.isTighter(than: $0.reach) }) ?? true else { continue }
                
                let route = try travel.route(taking: choice.taken, means: choice.means)
                weakest = (reach: reach, time: time, route: route)
            }
        } catch {
            return nil
        }
        guard let weakest, !weakest.reach.isTighter(than: gap) else { return nil }
        
        let sources = [first.source, second.source].sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        let bound = [
            JSONMember(name: "value", value: JSONValue(gap.value)),
            JSONMember(name: "strict", value: .bool(gap.isStrict))
        ]
        
        return CheckReason(check: Self.name, branch: branch, fields: [
            JSONMember(name: "entity", value: .string(first.entity)),
            JSONMember(name: "stays", value: .array(sources.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: bound))),
            JSONMember(name: "needed", value: JSONValue(weakest.time?.value ?? 0)),
            JSONMember(name: "route", value: JSONValue(weakest.route))
        ])
    }
    
    /// The routes the trip between the two may take: those that serve it in every history taken, a route with a period
    /// undecided, and of those that serve it in some the fastest (`TravelTime.fastest`) undecided; `nil` where one
    /// place may contain the other while either stay holds, or where what contains either is not read.
    private func tripRoutes(
        _ pair: (first: Whereabout, second: Whereabout),
        travel: TravelTime,
        in map: StageMap
    ) -> TripRoutes? {
        let (first, second) = pair
        if travel.isSettled(first.place, second.place) {
            guard !travel.isNested(first.place, second.place) else { return nil }
            
            let serving = travel.serving(first.place, second.place)
            
            return TripRoutes(
                atoms: [],
                taken: serving.filter { travel.routes[$0].period == nil },
                undecided: serving.filter { travel.routes[$0].period != nil }
            )
        }
        
        let reader = TripContainers(history: history, map: map)
        let froms = [first.from, second.from]
        let tos = [first.to, second.to]
        guard
            first.place != second.place,
            let leaving = reader.containers(of: first.place, from: froms, to: tos),
            let arriving = reader.containers(of: second.place, from: froms, to: tos),
            !leaving.maybe.contains(second.place),
            !arriving.maybe.contains(first.place)
        else {
            return nil
        }
        
        func serves(_ index: Int, _ one: Set<String>, _ other: Set<String>) -> Bool {
            let ends = travel.routes[index].places
            
            return one.contains(ends[0]) && other.contains(ends[1]) || one.contains(ends[1]) && other.contains(ends[0])
        }
        let maybe = (one: leaving.maybe.union([first.place]), other: arriving.maybe.union([second.place]))
        let sure = (one: leaving.sure.union([first.place]), other: arriving.sure.union([second.place]))
        let serving = travel.routes.indices.filter { index in
            travel.routes[index].holds(in: travel.branch) && serves(index, maybe.one, maybe.other)
        }
        let taken = serving.filter { travel.routes[$0].period == nil && serves($0, sure.one, sure.other) }
        let periodic = serving.filter { travel.routes[$0].period != nil }
        let unsure = serving.filter { travel.routes[$0].period == nil && !taken.contains($0) }
        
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
    private func gap(_ pair: (first: Whereabout, second: Whereabout)) -> Bound? {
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
    
    /// Whether the explained move may lie between the two in some history: one stay may be before it and the other
    /// after it. A stay is before it as a participant of its event or where it may end by the event's start, and
    /// after it where it may start from the event's end, as the stay it gives does.
    private func mayLie(between pair: (first: Whereabout, second: Whereabout), _ move: Whereabout) -> Bool {
        guard
            let event = move.event,
            let start = history.node(of: .event(event, .start)),
            let end = history.node(of: .event(event, .end))
        else {
            return true
        }
        
        func isBefore(_ stay: Whereabout) -> Bool {
            stay.event == move.event && !stay.isLocation || mayPrecede(stay.to, start)
        }
        func isAfter(_ stay: Whereabout) -> Bool {
            mayPrecede(end, stay.from)
        }
        
        return isBefore(pair.first) && isAfter(pair.second) || isBefore(pair.second) && isAfter(pair.first)
    }
    
    /// The means the trip between the two may have: where one stay ends by the other's start in every history, the
    /// later's `means` where no other stay may lie between and none where the later has none; otherwise none or the
    /// `means` of either.
    private func means(_ pair: (first: Whereabout, second: Whereabout), others: [Whereabout]) -> [String?] {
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
        
        let isAlone = others.allSatisfy { other in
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
        
        return history.distance(fromNode: from, toNode: to)?.most.map(\.isSatisfiable) ?? true
    }
    
    /// Whether `to` lies no earlier than `from` in every history.
    private func mustPrecede(_ from: Int?, _ to: Int?) -> Bool {
        guard let from, let to else { return false }
        
        return history.distance(fromNode: from, toNode: to)?.least.map { $0.value >= 0 } ?? false
    }
}
