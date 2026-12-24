//
//  TripRoute.swift
//  Akasha
//

/// A route that leads on a trip, by its index in `TravelTime.routes`: each of its places contains, or lies in, one of
/// the trip's two, one each. It bounds the trip where each contains its own, or where it takes no time; one that does
/// not gives the trip no travel time without one of its kind that does.
struct TripRoute: Hashable {
    // MARK: - Property
    let index: Int
    let isBounding: Bool
    
    // MARK: - Initializer
    init(index: Int, isBounding: Bool) {
        self.index = index
        self.isBounding = isBounding
    }
    
    // MARK: - Public
    // MARK: - Private
}
