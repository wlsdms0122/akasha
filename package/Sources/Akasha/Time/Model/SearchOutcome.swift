//
//  SearchOutcome.swift
//  Akasha
//

/// How a search for a placement of a network ends.
enum SearchOutcome: Equatable {
    // MARK: - Property
    /// A placement is shown to exist: built, or, for a network closed exactly, by its linear relaxation having a
    /// real one, on the starts of its alignments and steps where it holds any (`RelaxationBranchAndBound`).
    case found
    /// Every choice was visited and none leaves a placement: no history meets the constraints.
    case empty
    /// The search stopped at a resource limit before finding one: it proves nothing.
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
    
    /// The outcome of searches for a placement of each of several networks that together are one network, each
    /// placement of one combining with any of every other: `empty` where one is left with none, `found` where each
    /// finds one, `stopped` where one stops, and `unconfirmed` otherwise.
    init(allOf outcomes: [SearchOutcome]) {
        if outcomes.contains(.empty) {
            self = .empty
        } else if outcomes.allSatisfy({ $0 == .found }) {
            self = .found
        } else if outcomes.contains(.stopped) {
            self = .stopped
        } else {
            self = .unconfirmed
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
