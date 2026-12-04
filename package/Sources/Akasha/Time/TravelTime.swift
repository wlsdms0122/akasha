//
//  TravelTime.swift
//  Akasha
//

// The travel time of a trip between two places (AKASHA-4, Routes): the least `travel` of the general routes that
// serve it, and for a trip with a means the greater of that and the least `travel` of the routes with that means
// that serve it, where either exists; 0 where one place contains the other. A time is a least bound on how long the
// trip lasts, strict where no trip lasts exactly that long.
struct TravelTime {
    // MARK: - Property
    // The world's routes, in ascending code point order of their ids.
    let routes: [Route]
    // By route, the least its `travel` lasts; `nil` where its numbers leave `Int`'s range.
    private let leasts: [Bound?]
    private let containment: PlaceContainment
    
    // MARK: - Initializer
    init(canon: Canon, containment: PlaceContainment, reader: TimeFormReader) {
        let routes = canon.records.compactMap { record -> Route? in
            guard case let .route(route) = record.form else { return nil }
            
            return route
        }
        
        self.routes = routes
        self.leasts = routes.map { route in
            guard let lasting = try? reader.lasting(route.travel) else { return nil }
            
            return lasting.least ?? Bound(0)
        }
        self.containment = containment
    }
    
    // MARK: - Public
    // Whether one place contains the other, so the travel time is 0.
    func isNested(_ place: String, _ other: String) -> Bool {
        containment.contains(place, other) || containment.contains(other, place)
    }
    
    // The indices of the routes that serve a trip between the two places, either way: one of the route's places
    // contains the one and the other contains the other.
    func serving(_ place: String, _ other: String) -> [Int] {
        routes.indices.filter { index in
            let ends = routes[index].places
            
            return containment.contains(ends[0], place) && containment.contains(ends[1], other)
                || containment.contains(ends[1], place) && containment.contains(ends[0], other)
        }
    }
    
    // The travel time of a trip between the two places that may take the routes `taken`, by `means`; `nil` where
    // there is none.
    func time(
        between place: String,
        and other: String,
        taking taken: [Int],
        means: String?
    ) throws(TimeOverflow) -> Bound? {
        guard !isNested(place, other) else { return Bound(0) }
        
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
        guard let general else { return byMeans }
        guard let byMeans else { return general }
        
        return isBelow(general, byMeans) ? byMeans : general
    }
    
    // MARK: - Private
    // Whether a trip may last less under `least` than under `other`.
    private func isBelow(_ least: Bound, _ other: Bound) -> Bool {
        least.value < other.value || least.value == other.value && !least.isStrict && other.isStrict
    }
}
