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
    
    // MARK: - Initializer
    init(history: History, supervaluation: @escaping () -> Supervaluation) {
        self.history = history
        self.supervaluation = supervaluation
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
        
        return failing(supervaluation).compactMap { pair, key, map in
            reason(pair, of: key, in: map, supervaluation: supervaluation())
        }
    }
    
    // MARK: - Private
    /// The pairs that fail in every history with their stage and branch, those the bounds decide first.
    private func failing(
        _ supervaluation: () -> Supervaluation
    ) -> [(pair: StayPair, key: StageKey, map: StageMap)] {
        let map = history.map
        var failing: [(pair: StayPair, key: StageKey, map: StageMap)] = []
        var searched: [(pair: StayPair, key: StageKey, map: StageMap)] = []
        for branch in map.branches {
            let branchMap = map.reading(in: branch)
            let branchHistory = history.reading(in: branch)
            for entity in history.stays.entities {
                for key in branchMap.stages(meant: entity, stage: nil, at: nil) {
                    for pair in branchHistory.pairs(of: key) {
                        switch bounded(pair, of: key, in: branchMap) {
                        case .fails:
                            failing.append((pair: pair, key: key, map: branchMap))
                            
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
            let outcome = supervaluation().outcome(ofPassing: pair, of: key, in: map.branch)
            guard outcome == .empty, pair.gap(in: history) != nil else { continue }
            
            failing.append((pair: pair, key: key, map: map))
        }
        
        return failing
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
        let means = pair.means(in: history)
        let routes = tripRoutes(sets, pair, means: means, travel: travel, in: map)
        let periodic = routes.undecided.filter { travel.routes[$0.index].period != nil }
        guard ResourceLimits.current.allows(periodic.count, within: .periodicRoutes) else { return .fine }
        guard let reaches = reaches(of: routes, means: means, travel: travel) else { return .open }
        
        let gap = pair.gap(in: history)
        guard !reaches.strongest.isTighter(than: gap) else { return .fine }
        guard
            let gap,
            !first.mayBeEmpty,
            !second.mayBeEmpty,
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
        guard let gap = pair.gap(in: history) else { return nil }
        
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
            let least = travel.least(ofRoute: index)
            guard !candidates.contains(least) else { continue }
            
            candidates.append(least)
        }
        func isCarried(within most: Bound, by route: Int?) -> Bool {
            let outcome = supervaluation.outcome(
                ofCarrying: pair,
                of: key,
                within: most,
                by: route,
                in: map.branch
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
    
    /// The weakest and the strongest reach over the route sets and means the trip may have; `nil` where it may have
    /// none.
    private func reaches(
        of routes: TripRoutes,
        means: [CodePointString?],
        travel: TravelTime
    ) -> (weakest: Bound, strongest: Bound)? {
        var weakest: Bound?
        var strongest: Bound?
        for choice in travel.choices(of: routes, means: means) {
            let reach = travel.reach(of: travel.time(taking: choice.taken, means: choice.means))
            if strongest.map({ $0.isTighter(than: reach) }) ?? true {
                strongest = reach
            }
            if weakest.map({ reach.isTighter(than: $0) }) ?? true {
                weakest = reach
            }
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
    
    /// The routes the trip between the two may take: those that lead on it in every history taken, a route with a
    /// period undecided, and of those that lead on it in some, general or by one of `means`, the fastest
    /// (`TravelTime.fastest`) undecided. A route that bounds the trip in some histories and may lead on it without
    /// bounding it in others is held as both, each undecided. `sets` are the containers of the stays' places.
    private func tripRoutes(
        _ sets: TripContainers,
        _ pair: StayPair,
        means: [CodePointString?],
        travel: TravelTime,
        in map: StageMap
    ) -> TripRoutes {
        var taken: [TripRoute] = []
        var periodic: [TripRoute] = []
        var unsure: [TripRoute] = []
        for (index, route) in travel.routes.enumerated() where route.holds(in: travel.branch) {
            let left = route.places.map { end in containing(end, pair.first.place, within: sets.leaving) }
            let reached = route.places.map { end in containing(end, pair.second.place, within: sets.arriving) }
            let leads = joined(
                zip(route.places, left).map { $1.or(inside($0, pair.first.place, during: pair, in: map)) },
                zip(route.places, reached).map { $1.or(inside($0, pair.second.place, during: pair, in: map)) }
            )
            guard leads.maybe else { continue }
            
            let bounds = travel.takesNoTime(index) ? leads : joined(left, reached)
            let read = [true, false].filter { $0 ? bounds.maybe : !bounds.sure }.map { isBounding in
                TripRoute(index: index, isBounding: isBounding)
            }
            if route.period != nil {
                periodic += read
            } else if leads.sure, read.count == 1 {
                taken += read
            } else if route.means == nil || means.contains(route.means) {
                unsure += read
            }
        }
        
        return TripRoutes(condition: .always, taken: taken, undecided: periodic + travel.fastest(of: unsure))
    }
    
    /// Whether a route joins the trip's two places either way, by whether each of its own two meets the one left and
    /// the one reached.
    private func joined(_ left: [Modality], _ reached: [Modality]) -> Modality {
        left[0].and(reached[1]).or(left[1].and(reached[0]))
    }
    
    /// Whether `end` is `place` or contains it over the two stays.
    private func containing(
        _ end: String,
        _ place: String,
        within containers: (sure: Set<String>, maybe: Set<String>)
    ) -> Modality {
        Modality(
            sure: end == place || containers.sure.contains(end),
            maybe: end == place || containers.maybe.contains(end)
        )
    }
    
    /// Whether `end` lies in `place` over the two stays; where that is not read, it may.
    private func inside(_ end: String, _ place: String, during pair: StayPair, in map: StageMap) -> Modality {
        let containment = history.travel.containment
        guard !containment.isStatic(end) else {
            let isInside = containment.contains(place, end)
            
            return Modality(sure: isInside, maybe: isInside)
        }
        // What goes along with the entity is in no place (`ContainmentReader.linking(without:)`).
        let leaver = pair.first.entity
        if case .mover(leaver) = containment.climb(from: end, to: nil) {
            return Modality(sure: false, maybe: false)
        }
        
        let read = WindowContainmentReader(history: history, map: map).containers(
            of: end,
            from: [pair.first.from, pair.second.from],
            to: [pair.first.to, pair.second.to]
        )
        guard let read else {
            return Modality(sure: false, maybe: containment.possibleContainers(of: end).contains(place))
        }
        
        return Modality(
            sure: read.sure.contains(place) && !read.maybe.contains(leaver),
            maybe: read.maybe.contains(place)
        )
    }
}
