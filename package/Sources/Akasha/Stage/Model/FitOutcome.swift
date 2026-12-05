//
//  FitOutcome.swift
//  Akasha
//

// What `fit` finds for a point (AKASHA-6, Fit): the stretches where it can lie, or that this implementation cannot
// find them exactly.
enum FitOutcome: Equatable {
    // MARK: - Property
    // Each as instants from instant 0 of the reference calendar, disjoint and in time order.
    case stretches([DistanceRange])
    // The network holds more than differences, or its search is cut or finds too many solutions, where the bounds
    // the solver leaves are not the placements themselves.
    case undecided
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
