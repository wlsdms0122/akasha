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
    case stopped
    /// The search settled networks, but no placement built within them meets every constraint: it proves nothing.
    case unconfirmed
    
    // MARK: - Initializer
    /// The outcome of searches for a placement of any of several networks: `found` where one finds one, `empty` where
    /// each is left with none, and `stopped` otherwise.
    init(anyOf outcomes: [SearchOutcome]) {
        if outcomes.contains(.found) {
            self = .found
        } else if outcomes.allSatisfy({ $0 == .empty }) {
            self = .empty
        } else {
            self = .stopped
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
