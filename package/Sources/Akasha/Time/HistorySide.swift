//
//  HistorySide.swift
//  Akasha
//

/// The histories of one side of an `open` item, those in which the proposition is true or those in which it is false:
/// the records' constraints with the side's, their solutions (`TimeNetwork.solutions()`), and the choices the histories
/// make with their nodes in those solutions.
struct HistorySide {
    // MARK: - Property
    let solutions: Solutions
    /// Each choice with the branch it is read in, one every branch shares with any.
    let choices: [(branch: String?, choice: Choice)]
    /// The records' constraints with the side's, whose nodes number every node of `choices`.
    private let network: TimeNetwork
    
    // MARK: - Initializer
    init(network: TimeNetwork, solutions: Solutions, choices: [(branch: String?, choice: Choice)]) {
        self.network = network
        self.solutions = solutions
        self.choices = choices
    }
    
    // MARK: - Public
    /// Whether some history of the side meets the constraint.
    func admits(_ constraint: TimeConstraint) throws -> Bool {
        try admits([constraint])
    }
    
    /// Whether some history of the side meets every one of the constraints.
    func admits(_ constraints: [TimeConstraint]) throws -> Bool {
        try held(constraints) != nil
    }
    
    /// The solutions of the side's constraints with `constraints`, the histories of the side in which each holds; `nil`
    /// where none does.
    func admitting(_ constraints: [TimeConstraint]) throws -> Solutions? {
        try held(constraints)?.solutions()
    }
    
    // MARK: - Private
    /// The side's constraints with `constraints`; `nil` where no history meets them. Throws `UndecidedSearch` where the
    /// search finds no placement it confirms, stopped or unconfirmed, as no reading of the side is exact there.
    private func held(_ constraints: [TimeConstraint]) throws -> TimeNetwork? {
        let held = network.adding(constraints)
        switch held.outcome {
        case .found:
            return held
            
        case .empty:
            return nil
            
        case .stopped, .unconfirmed:
            throw UndecidedSearch()
        }
    }
}
