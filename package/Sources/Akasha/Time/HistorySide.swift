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
    let choices: [Choice]
    /// The records' constraints with the side's, whose nodes number every node of `choices`.
    private let network: TimeNetwork
    
    // MARK: - Initializer
    init(network: TimeNetwork, solutions: Solutions, choices: [Choice]) {
        self.network = network
        self.solutions = solutions
        self.choices = choices
    }
    
    // MARK: - Public
    /// Whether some history of the side meets the constraint.
    func admits(_ constraint: TimeConstraint) throws -> Bool {
        switch network.adding([constraint]).outcome {
        case .found:
            return true
            
        case .empty:
            return false
            
        case .stopped, .unconfirmed:
            throw UndecidedSearch()
        }
    }
    
    /// The solutions of the side's constraints with `constraint`, the histories of the side in which it holds; `nil`
    /// where none does.
    func admitting(_ constraint: TimeConstraint) throws -> Solutions? {
        let held = network.adding([constraint])
        switch held.outcome {
        case .found:
            return held.solutions()
            
        case .empty:
            return nil
            
        case .stopped, .unconfirmed:
            throw UndecidedSearch()
        }
    }
    
    // MARK: - Private
}
