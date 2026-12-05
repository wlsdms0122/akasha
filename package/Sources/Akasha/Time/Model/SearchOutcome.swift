//
//  SearchOutcome.swift
//  Akasha
//

/// How a search for a placement of a network ends.
enum SearchOutcome: Equatable {
    // MARK: - Property
    /// A placement is found.
    case found
    /// Every choice was visited and none leaves a placement: no history meets the constraints.
    case empty
    /// The search stopped at its visit limit before finding one: it proves nothing.
    case cut
    /// The search settled networks, but no placement built within them meets every constraint: it proves nothing.
    case unconfirmed
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
