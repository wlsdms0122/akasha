//
//  FitAnswer.swift
//  Akasha
//

/// What `fit` finds for a point (AKASHA-6, Fit): the stretches where it can lie, and those this implementation has not
/// decided. Each list is disjoint and in time order, as instants from instant 0 of the reference calendar, and the two
/// are disjoint; every instant where the point can lie lies in one of them.
struct FitAnswer: Equatable {
    // MARK: - Property
    /// Each instant of these is one where the point can lie.
    let stretches: [DistanceRange]
    let undecided: [DistanceRange]
    
    // MARK: - Initializer
    init(stretches: [DistanceRange], undecided: [DistanceRange] = []) {
        self.stretches = stretches
        self.undecided = undecided
    }
    
    // MARK: - Public
    // MARK: - Private
}
