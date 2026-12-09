//
//  TravelTime.swift
//  Akasha
//

/// The travel time of a trip between two places: the least `travel` of the general routes that serve it, and for a trip
/// with a means the greater of that and the least `travel` of the routes with that means that serve it, where either
/// exists; 0 where one place contains the other. A time is a least bound on how long the trip lasts, strict where no
/// trip lasts exactly that long. A trip is served only by the routes that hold in the branch read in, the world's first
/// unless `reading(in:)` gives another.
struct TravelTime {
    // MARK: - Property
    private(set) var branch: String?
    /// The world's routes, in ascending code point order of their ids.
    let routes: [Route]
    /// The routes' ids, in the order of `routes`.
    private let ids: [String]
    /// By route, the least its `travel` lasts; `nil` where its numbers leave `Int`'s range.
    private let leasts: [Bound?]
    let containment: PlaceContainment
    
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
        self.leasts = routes.map { route in
            guard let lasting = try? reader.lasting(route.travel) else { return nil }
            
            return lasting.least ?? Bound(0)
        }
        self.containment = containment
    }
    
    // MARK: - Public
    /// The same routes, read in `branch`.
    func reading(in branch: String?) -> TravelTime {
        var travel = self
        travel.branch = branch
        
        return travel
    }
    
    /// Whether what contains each place is the same at every instant of every history (`PlaceContainment.isStatic`),
    /// so nesting and serving are read once for the trip.
    func isSettled(_ place: String, _ other: String) -> Bool {
        containment.isStatic(place) && containment.isStatic(other)
    }
    
    /// Whether one place contains the other, so the travel time is 0.
    func isNested(_ place: String, _ other: String) -> Bool {
        containment.contains(place, other) || containment.contains(other, place)
    }
    
    /// The indices of the routes that serve a trip between the two places, either way, in the branch read in: one of
    /// the route's places contains the one and the other contains the other.
    func serving(_ place: String, _ other: String) -> [Int] {
        routes.indices.filter { index in
            let ends = routes[index].places
            guard routes[index].holds(in: branch) else { return false }
            
            return containment.contains(ends[0], place) && containment.contains(ends[1], other)
                || containment.contains(ends[1], place) && containment.contains(ends[0], other)
        }
    }
    
    /// Each set of routes a trip may take and each means it may have: the routes `routes` takes, with any of those it
    /// may or may not take, by each of `means`.
    func choices(of routes: TripRoutes, means: [String?]) -> [(taken: [Int], means: String?)] {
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
        taking taken: [Int],
        means: String?
    ) throws(TimeOverflow) -> Bound? {
        guard !isNested(place, other) else { return Bound(0) }
        
        return try time(taking: taken, means: means)
    }
    
    /// The travel time of a trip between two places neither of which contains the other, that may take the routes
    /// `taken`, by `means`; `nil` where there is none.
    func time(taking taken: [Int], means: String?) throws(TimeOverflow) -> Bound? {
        let kinds = try leastTravel(of: taken, means: means)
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
    
    /// The least id of the routes that give the travel time of that trip; `nil` where it has none, or where one place
    /// contains the other and no route gives it.
    func route(
        between place: String,
        and other: String,
        taking taken: [Int],
        means: String?
    ) throws(TimeOverflow) -> String? {
        guard !isNested(place, other) else { return nil }
        
        return try route(taking: taken, means: means)
    }
    
    /// The least id of the routes that give the travel time of a trip between two places neither of which contains
    /// the other, that may take the routes `taken`, by `means`; `nil` where it has none.
    func route(taking taken: [Int], means: String?) throws(TimeOverflow) -> String? {
        guard let time = try time(taking: taken, means: means) else { return nil }
        
        let kinds = try leastTravel(of: taken, means: means)
        let giving = taken.filter { index in
            guard leasts[index] == time else { return false }
            
            return routes[index].means == nil ? kinds.general == time : kinds.byMeans == time
        }
        
        return giving.min().map { ids[$0] }
    }
    
    /// The least the route at `index` of `routes` lasts; `nil` where its numbers leave `Int`'s range.
    func least(ofRoute index: Int) -> Bound? {
        leasts[index]
    }
    
    /// Of the routes at `indices`, the general one with the least `travel` and, for each means, the one with it, the
    /// least id where several tie, and every one whose numbers leave `Int`'s range. A trip that may take any of them
    /// has no weaker travel time than with these alone or none of them, since each kind's least alone counts.
    func fastest(of indices: [Int]) -> [Int] {
        var fastest: [String?: Int] = [:]
        var overflowing: [Int] = []
        for index in indices.sorted() {
            guard let least = leasts[index] else {
                overflowing.append(index)
                continue
            }
            
            let means = routes[index].means
            if let kept = fastest[means], let keptLeast = leasts[kept], !isBelow(least, keptLeast) { continue }
            
            fastest[means] = index
        }
        
        return (Array(fastest.values) + overflowing).sorted()
    }
    
    // MARK: - Private
    /// The least `travel` of the general routes among `taken`, and of those with `means`; each `nil` where none is.
    private func leastTravel(
        of taken: [Int],
        means: String?
    ) throws(TimeOverflow) -> (general: Bound?, byMeans: Bound?) {
        var general: Bound?
        var byMeans: Bound?
        for index in taken {
            guard let least = leasts[index] else { throw TimeOverflow() }
            
            if routes[index].means == nil {
                general = general.map { isBelow(least, $0) ? least : $0 } ?? least
            } else if means != nil, routes[index].means == means {
                byMeans = byMeans.map { isBelow(least, $0) ? least : $0 } ?? least
            }
        }
        
        return (general: general, byMeans: byMeans)
    }
    
    /// Whether a trip may last less under `least` than under `other`.
    private func isBelow(_ least: Bound, _ other: Bound) -> Bool {
        least.value < other.value || least.value == other.value && !least.isStrict && other.isStrict
    }
}
