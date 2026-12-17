//
//  SimplexCheck.swift
//  Akasha
//

/// Whether the bounds asserted on a general simplex hold together.
enum SimplexCheck: Equatable {
    // MARK: - Property
    case feasible
    /// The identifiers of asserted bounds that alone have no solution: a Farkas explanation.
    case infeasible(explanation: Set<Int>)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}

