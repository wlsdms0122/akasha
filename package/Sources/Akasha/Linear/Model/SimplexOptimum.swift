//
//  SimplexOptimum.swift
//  Akasha
//

/// The least or the most of a term under the bounds asserted on a general simplex.
enum SimplexOptimum: Equatable {
    // MARK: - Property
    /// The optimum, reached where its `delta` is zero and approached only, not reached, elsewhere.
    case bounded(DeltaRational)
    /// The term takes values past any number on that side.
    case unbounded
    /// The bounds have no solution; the identifiers are a Farkas explanation.
    case infeasible(explanation: Set<Int>)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}

