//
//  TravelTime.swift
//  Akasha
//

/// The travel time of a trip between two places: the least `travel` of the general routes that lead on it, where one of
/// them bounds it, and for a trip with a means the greater of that and the least of the routes with that means, read
/// alike, where either exists; 0 where one place contains the other. A time is a least bound on how long the trip
/// lasts, strict where no trip lasts exactly that long. Only the routes that hold in the branch read in lead on a trip,
/// the world's first unless `reading(in:)` gives another.
struct TravelTime {
    // MARK: - Property
    private(set) var branch: String?
    /// The world's routes, in ascending code point order of their ids.
    let routes: [Route]
    /// The routes' ids, in the order of `routes`.
    let ids: [String]
    /// By route, the least its `travel` lasts.
    private let leasts: [Bound]
    let containment: PlaceContainment
    /// The places of routes that move, or lie in one that does.
    let movingEnds: [String]
    
    // MARK: - Initializer
    init(canon: Canon, containment: PlaceContainment, reader: TimeFormReader) {
        let records = canon.records.compactMap { record -> (id: String, route: Route)? in
            guard case let .route(route) = record.form else { return nil }
            
            return (id: record.id, route: route)
        }
        let routes = records.map(\.route)
        
        self.branch = canon.branches.first
        self.routes = routes
        self.ids = records.map(\.id)
        self.leasts = routes.map { reader.lasting($0.travel).least ?? Bound(0) }
        self.containment = containment
        self.movingEnds = Set(routes.flatMap(\.places)).filter { !containment.isStatic($0) }
    }
    
    // MARK: - Public
    /// The same routes, read in `branch`.
    func reading(in branch: String?) -> TravelTime {
        var travel = self
        travel.branch = branch
        
        return travel
    }
    
    /// Whether one place contains the other, so the travel time is 0.
    func isNested(_ place: String, _ other: String) -> Bool {
        containment.contains(place, other) || containment.contains(other, place)
    }
    
    /// The furthest an instant may lie from a stay at `place` and be too near for a trip without a means between that
    /// and `other`, in some history of the branch read in: the most of the routes that take time and may bound the
    /// trip, one place of each containing the one then and its other the other. Of each no more than one that leads on
    /// the trip wherever it bounds it, and of all no more than one that leads on it in every history. `nil` where none
    /// may bound it.
    func longestReach(from place: String, to other: String) -> Bound? {
        let general = routes.indices.filter { routes[$0].holds(in: branch) && routes[$0].means == nil }
        func joining(_ left: [String], _ right: [String]) -> [Int] {
            general.filter { index in
                let ends = routes[index].places
                
                return left.contains(ends[0]) && right.contains(ends[1])
                    || left.contains(ends[1]) && right.contains(ends[0])
            }
        }
        // A route with a period may not be taken, and says nothing of the others then.
        func capped(_ most: Bound, _ left: [String], _ right: [String]) -> Bound {
            joining(left, right).filter { routes[$0].period == nil }.map { reach(of: leasts[$0]) }.reduce(most) {
                $1.isTighter(than: $0) ? $1 : $0
            }
        }
        let reaches = joining(
            [place] + containment.possibleContainers(of: place),
            [other] + containment.possibleContainers(of: other)
        ).filter { !takesNoTime($0) }.map { index in
            let ends = routes[index].places.map { [$0] + containment.fixedContainers(of: $0) }
            
            return capped(reach(of: leasts[index]), ends[0], ends[1])
        }
        
        return reaches.max { $0.isTighter(than: $1) }.map { most in
            capped(
                most,
                [place] + containment.containersWhileExisting(of: place),
                [other] + containment.fixedContainers(of: other)
            )
        }
    }
    
    /// The routes that lead on a trip between the two places, either way, in the branch read in, where neither place
    /// moves nor holds a place of a route that moves, but one that goes along with the trip and so lies in neither.
    /// `isStill` tells a place of a route that does not move.
    func leading(_ place: String, _ other: String, where isStill: (String) -> Bool) -> [TripRoute] {
        func joins(_ ends: [String], by holds: (String, String) -> Bool) -> Bool {
            holds(ends[0], place) && holds(ends[1], other) || holds(ends[1], place) && holds(ends[0], other)
        }
        
        return routes.indices.compactMap { index in
            let ends = routes[index].places
            let isLeading = joins(ends) { end, place in
                containment.contains(end, place) || isStill(end) && containment.contains(place, end)
            }
            guard routes[index].holds(in: branch), isLeading else { return nil }
            
            return TripRoute(index: index, isBounding: takesNoTime(index) || joins(ends, by: containment.contains))
        }
    }
    
    /// Each set of routes a trip may take and each means it may have: the routes `routes` takes, with any of those it
    /// may or may not take, by each of `means`.
    func choices(of routes: TripRoutes, means: [CodePointString?]) -> [(taken: [TripRoute], means: CodePointString?)] {
        (0..<(1 << routes.undecided.count)).flatMap { mask in
            let chosen = routes.undecided.indices.filter { mask & (1 << $0) != 0 }.map { routes.undecided[$0] }
            
            return means.map { (taken: routes.taken + chosen, means: $0) }
        }
    }
    
    /// The travel time of a trip between the two places that may take the routes `taken`, by `means`; `nil` where
    /// there is none.
    func time(
        between place: String,
        and other: String,
        taking taken: [TripRoute],
        means: CodePointString?
    ) -> Bound? {
        guard !isNested(place, other) else { return Bound(0) }
        
        return time(taking: taken, means: means)
    }
    
    /// The travel time of a trip between two places neither of which contains the other, that may take the routes
    /// `taken`, by `means`; `nil` where there is none.
    func time(taking taken: [TripRoute], means: CodePointString?) -> Bound? {
        let kinds = leastTravel(of: taken, means: means)
        guard let general = kinds.general else { return kinds.byMeans }
        guard let byMeans = kinds.byMeans else { return general }
        
        return isBelow(general, byMeans) ? byMeans : general
    }
    
    /// How far apart two instants may lie and be too near for the travel time `time`: less than it, or up to it where
    /// no trip lasts exactly that long; with no travel time, 0, as only being in both at once is ruled out. A travel
    /// time of 0 leaves none too near.
    func reach(of time: Bound?) -> Bound {
        time.map { Bound($0.value, isStrict: !$0.isStrict) } ?? Bound(0)
    }
    
    /// Whether the route at `index` of `routes` may be taken in no time, so it leaves no two places apart.
    func takesNoTime(_ index: Int) -> Bool {
        reach(of: leasts[index]).isTighter(than: Bound(0))
    }
    
    /// The least the route at `index` of `routes` lasts.
    func least(ofRoute index: Int) -> Bound {
        leasts[index]
    }
    
    /// Of `led`, the general route with the least `travel` and, for each means, the one with it, of those that bound
    /// the trip and of those that do not, the least id where several tie. A trip that may take any of them has no
    /// weaker travel time than with some of these alone, since each kind's least alone counts, where one bounds it.
    func fastest(of led: [TripRoute]) -> [TripRoute] {
        [true, false].flatMap { isBounding in
            var fastest: [CodePointString?: Int] = [:]
            for index in led.filter({ $0.isBounding == isBounding }).map(\.index).sorted() {
                let least = leasts[index]
                let means = routes[index].means
                if let kept = fastest[means], !isBelow(least, leasts[kept]) { continue }
                
                fastest[means] = index
            }
            
            return fastest.values.sorted().map { TripRoute(index: $0, isBounding: isBounding) }
        }
    }
    
    /// Whether a trip may last less under `least` than under `other`.
    func isBelow(_ least: Bound, _ other: Bound) -> Bool {
        least.value < other.value || least.value == other.value && !least.isStrict && other.isStrict
    }
    
    // MARK: - Private
    /// The least `travel` of the general routes among `taken`, and of those with `means`; each `nil` where none of its
    /// kind bounds the trip.
    private func leastTravel(
        of taken: [TripRoute],
        means: CodePointString?
    ) -> (general: Bound?, byMeans: Bound?) {
        func least(ofKind kind: CodePointString?) -> Bound? {
            let routes = taken.filter { routes[$0.index].means == kind }
            guard routes.contains(where: \.isBounding) else { return nil }
            
            return routes.map { leasts[$0.index] }.min { isBelow($0, $1) }
        }
        
        return (general: least(ofKind: nil), byMeans: means.flatMap { least(ofKind: $0) })
    }
}
