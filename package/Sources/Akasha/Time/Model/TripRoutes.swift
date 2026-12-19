//
//  TripRoutes.swift
//  Akasha
//

/// The routes a trip may take in the histories where `condition` holds: `taken` it may take, and `undecided` it may or
/// may not, by their indices in `TravelTime.routes`.
struct TripRoutes {
    // MARK: - Property
    let condition: TimeConstraint
    let taken: [Int]
    let undecided: [Int]
    
    // MARK: - Initializer
    init(condition: TimeConstraint, taken: [Int], undecided: [Int]) {
        self.condition = condition
        self.taken = taken
        self.undecided = undecided
    }
    
    // MARK: - Public
    // MARK: - Private
}
