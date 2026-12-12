//
//  PairState.swift
//  Akasha
//

/// What the bounds `History` gives decide of a pair of stays the `travel` check compares.
enum PairState {
    // MARK: - Property
    /// The pair fails in every history.
    case fails
    /// The pair is fine in some history, or a limit stopped the reading and the pair is not reported.
    case fine
    /// The bounds do not decide the pair, so the histories are searched.
    case open
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
