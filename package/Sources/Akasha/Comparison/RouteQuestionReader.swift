//
//  RouteQuestionReader.swift
//  Akasha
//

/// Reads the `route` open questions of a branch: each entity and two places with the pairs of stays of one stage there
/// whose time between is less, in every history, than the shortest recorded route time of the trip, read as the
/// `travel` check reads stays and stages. A pair is left out where that time is not decided, and where in some history
/// an explained move lies between them or either place contains the other when the trip leaves or arrives; of pairs
/// with different times the least is written.
struct RouteQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    private let containment: PlaceContainment
    private let places: [String]
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        let containment = PlaceContainment(canon: world.canon)
        let routes = world.history.travel.routes
        
        self.world = world
        self.containment = containment
        self.places = Array(Set(routes.flatMap(\.places))).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    // MARK: - Public
    func questions(in branch: String?) -> [OpenQuestionEntry] {
        let history = world.history.reading(in: branch)
        var found: [[String]: (trips: JSONEntryList, events: [String], known: Bound)] = [:]
        for entity in history.stays.entities {
            for key in history.map.stages(meant: entity, stage: nil, at: nil) {
                for pair in history.pairs(of: key) {
                    guard let (gap, known) = question(pair, of: key, in: history) else { continue }
                    
                    let (first, second) = pair.stays
                    let places = sorted([first.place, second.place])
                    let stays = sorted([first.source, second.source])
                    var entry = found[[entity] + places] ?? (trips: JSONEntryList(), events: [], known: known)
                    entry.trips.append(json(of: stays, gap: gap), orderedBy: stays)
                    entry.events += [first.event, second.event].compactMap { $0 }
                    entry.known = isBelow(known, entry.known) ? known : entry.known
                    found[[entity] + places] = entry
                }
            }
        }
        
        return found.map { key, entry in
            OpenQuestionEntry(
                kind: .route,
                key: key,
                json: json(of: key, trips: entry.trips.values, known: entry.known),
                events: entry.events
            )
        }
    }
    
    // MARK: - Private
    private func json(of stays: [String], gap: Bound) -> JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "stays", value: .array(stays.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: [
                JSONMember(name: "value", value: JSONValue(gap.value)),
                JSONMember(name: "strict", value: .bool(gap.isStrict))
            ])))
        ]))
    }
    
    private func json(of key: [String], trips: [JSONValue], known: Bound) -> JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "kind", value: .string(OpenQuestionKind.route.rawValue)),
            JSONMember(name: "entity", value: .string(key[0])),
            JSONMember(name: "places", value: .array(key.dropFirst().map { .string($0) })),
            JSONMember(name: "trips", value: .array(trips)),
            JSONMember(name: "known", value: JSONValue(known.value))
        ]))
    }
    
    /// The most time between the pair and its shortest recorded route time, where the time is less than it in every
    /// history and no history has the trip need no route.
    private func question(
        _ pair: StayPair,
        of key: StageKey,
        in history: History
    ) -> (Bound, Bound)? {
        let (first, second) = pair.stays
        guard !history.travel.isNested(first.place, second.place), let gap = pair.gap(in: history) else { return nil }
        
        var times: [Bound?] = []
        for means in pair.means(in: history) {
            for isUndecidedTaken in [false, true] {
                times.append(shortestRouteTime(
                    between: first.place,
                    and: second.place,
                    means: means,
                    undecided: isUndecidedTaken,
                    travel: history.travel,
                    leaver: key.entity
                ))
            }
        }
        guard let known = times.first ?? nil, times.allSatisfy({ $0 == known }) else { return nil }
        
        let reach = history.travel.reach(of: known)
        guard !reach.isTighter(than: gap) else { return nil }
        
        let isExplained = (pair.others + [first, second]).contains(where: \.isExplained)
        let isSettled = containment.isStatic(first.place) && containment.isStatic(second.place)
            && !first.mayBeEmpty && !second.mayBeEmpty
        if isExplained || !isSettled {
            let outcome = world.supervaluation.outcome(ofExplaining: pair, of: key, in: history.map.branch)
            guard outcome == .empty else { return nil }
        }
        
        return (gap, known)
    }
    
    /// The least total `travel` over chains of the routes for `means` that hold in the branch `travel` reads in, from
    /// `place`, a place in it or one containing it but not `other` to `other`, a place in it or one containing it but
    /// not `place`, where one of them joins two places that contain the two. Where `undecided` holds, it takes the
    /// routes with `period` too, and the places that move into either.
    private func shortestRouteTime(
        between place: String,
        and other: String,
        means: CodePointString?,
        undecided: Bool,
        travel: TravelTime,
        leaver: String
    ) -> Bound? {
        let edges = travel.routes.indices.compactMap { index -> (ends: [String], least: Bound)? in
            let route = travel.routes[index]
            guard
                route.holds(in: travel.branch),
                route.means == means,
                undecided || route.period == nil
            else {
                return nil
            }
            
            return (ends: route.places, least: travel.least(ofRoute: index))
        }
        let starts = places.filter { containment.contains($0, place) && !containment.contains($0, other) }
        let ends = places.filter { containment.contains($0, other) && !containment.contains($0, place) }
        guard shortest(from: starts, to: ends, over: edges) != nil else { return nil }
        
        return shortest(
            from: starts + inside(place, undecided: undecided, leaver: leaver),
            to: ends + inside(other, undecided: undecided, leaver: leaver),
            over: edges
        )
    }
    
    /// The places of routes in `place`, one that moves among them where `undecided` holds and some history puts it
    /// there; none that goes along with `leaver`.
    private func inside(_ place: String, undecided: Bool, leaver: String) -> [String] {
        places.filter { end in
            guard end != place else { return false }
            guard !containment.isStatic(end) else { return containment.contains(place, end) }
            if case .mover(leaver) = containment.climb(from: end, to: nil) {
                return false
            }
            
            return undecided && containment.possibleContainers(of: end).contains(place)
        }
    }
    
    /// The least total over chains of `edges`, each joined to the next at one place, from one of `starts` to one of
    /// `ends` (Bellman-Ford).
    private func shortest(
        from starts: [String],
        to ends: [String],
        over edges: [(ends: [String], least: Bound)]
    ) -> Bound? {
        var reached: [String: Bound] = [:]
        for start in starts {
            reached[start] = Bound(0)
        }
        for _ in 0...edges.count {
            var isChanged = false
            for edge in edges {
                for (from, to) in [(edge.ends[0], edge.ends[1]), (edge.ends[1], edge.ends[0])] {
                    guard let start = reached[from] else { continue }
                    
                    let total = start.adding(edge.least)
                    guard reached[to].map({ isBelow(total, $0) }) ?? true else { continue }
                    
                    reached[to] = total
                    isChanged = true
                }
            }
            guard isChanged else { break }
        }
        
        return ends.compactMap { reached[$0] }.min { isBelow($0, $1) }
    }
    
    private func sorted(_ ids: [String]) -> [String] {
        ids.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    /// Whether a trip may last less under `least` than under `other`.
    private func isBelow(_ least: Bound, _ other: Bound) -> Bool {
        least.value < other.value || least.value == other.value && !least.isStrict && other.isStrict
    }
}
