//
//  TripRoutes.swift
//  Akasha
//

/// The routes a trip may take in the histories where `condition` holds: `taken` it may take, and `undecided` it may or
/// may not.
struct TripRoutes {
    // MARK: - Property
    let condition: TimeConstraint
    let taken: [TripRoute]
    let undecided: [TripRoute]
    
    // MARK: - Initializer
    init(condition: TimeConstraint, taken: [TripRoute], undecided: [TripRoute]) {
        self.condition = condition
        self.taken = taken
        self.undecided = undecided
    }
    
    // MARK: - Public
    // MARK: - Private
}
