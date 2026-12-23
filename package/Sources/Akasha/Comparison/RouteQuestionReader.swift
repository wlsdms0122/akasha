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
        var found: [[String]: (trips: [(stays: [String], gap: Bound)], events: [String], known: Bound)] = [:]
        for entity in history.stays.entities {
            for key in history.map.stages(meant: entity, stage: nil, at: nil) {
                for pair in history.pairs(of: key) {
                    guard let (gap, known) = question(pair, of: key, in: history) else { continue }
                    
                    let (first, second) = pair.stays
                    let places = sorted([first.place, second.place])
                    let trip = (stays: sorted([first.source, second.source]), gap: gap)
                    var entry = found[[entity] + places] ?? (trips: [], events: [], known: known)
                    if !entry.trips.contains(where: { $0.stays == trip.stays }) {
                        entry.trips.append(trip)
                        entry.events += [first.event, second.event].compactMap { $0 }
                    }
                    entry.known = isBelow(known, entry.known) ? known : entry.known
                    found[[entity] + places] = entry
                }
            }
        }
        
        return found.map { key, entry in
            OpenQuestionEntry(
                kind: .route,
                key: key,
                json: json(of: key, trips: entry.trips, known: entry.known),
                events: entry.events
            )
        }
    }
    
    // MARK: - Private
    private func json(of key: [String], trips: [(stays: [String], gap: Bound)], known: Bound) -> JSONValue {
        let ordered = trips.sorted { first, second in
            for (one, other) in zip(first.stays, second.stays) where one != other {
                return one.utf8.lexicographicallyPrecedes(other.utf8)
            }
            
            return false
        }
        let written = ordered.map { trip in
            JSONValue.object(JSONObject(distinct: [
                JSONMember(name: "stays", value: .array(trip.stays.map { .string($0) })),
                JSONMember(name: "gap", value: .object(JSONObject(distinct: [
                    JSONMember(name: "value", value: JSONValue(trip.gap.value)),
                    JSONMember(name: "strict", value: .bool(trip.gap.isStrict))
                ])))
            ]))
        }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "kind", value: .string(OpenQuestionKind.route.rawValue)),
            JSONMember(name: "entity", value: .string(key[0])),
            JSONMember(name: "places", value: .array(key.dropFirst().map { .string($0) })),
            JSONMember(name: "trips", value: .array(written)),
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
            for isPeriodicTaken in [false, true] {
                times.append(shortestRouteTime(
                    between: first.place,
                    and: second.place,
                    means: means,
                    periodic: isPeriodicTaken,
                    travel: history.travel
                ))
            }
        }
        guard let known = times.first ?? nil, times.allSatisfy({ $0 == known }) else { return nil }
        
        let reach = history.travel.reach(of: known)
        guard !reach.isTighter(than: gap) else { return nil }
        
        let isExplained = (pair.others + [first, second]).contains(where: \.isExplained)
        if isExplained || !containment.isStatic(first.place) || !containment.isStatic(second.place) {
            let outcome = world.supervaluation.outcome(ofExplaining: pair, of: key, in: history.map.branch)
            guard outcome == .empty else { return nil }
        }
        
        return (gap, known)
    }
    
    /// The least total `travel` over chains of the routes for `means` that hold in the branch `travel` reads in, from
    /// a place containing `place` but not `other` to a place containing `other` but not `place`, taking the routes
    /// with `period` where `periodic` holds.
    private func shortestRouteTime(
        between place: String,
        and other: String,
        means: String?,
        periodic: Bool,
        travel: TravelTime
    ) -> Bound? {
        let edges = travel.routes.indices.compactMap { index -> (ends: [String], least: Bound)? in
            let route = travel.routes[index]
            guard
                route.holds(in: travel.branch),
                route.means == means,
                periodic || route.period == nil
            else {
                return nil
            }
            
            return (ends: route.places, least: travel.least(ofRoute: index))
        }
        var reached: [String: Bound] = [:]
        let starts = places.filter { containment.contains($0, place) && !containment.contains($0, other) }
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
        let ends = places.filter { containment.contains($0, other) && !containment.contains($0, place) }
        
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
