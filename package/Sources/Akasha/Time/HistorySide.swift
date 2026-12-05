//
//  HistorySide.swift
//  Akasha
//

/// The histories of one side of an `open` item (AKASHA-6, Grounds), those in which the proposition is true or those
/// in which it is false: the records' constraints with the side's, every solution of them, and the choices the
/// histories make with their nodes in those solutions.
struct HistorySide {
    // MARK: - Property
    let solutions: [DistanceMatrix]
    let choices: [Choice]
    /// The records' constraints with the side's, whose nodes number every node of `choices`.
    private let network: TimeNetwork
    
    // MARK: - Initializer
    init(network: TimeNetwork, solutions: [DistanceMatrix], choices: [Choice]) {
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
            
        case .cut, .unconfirmed:
            throw UndecidedSearch()
        }
    }
    
    /// Every solution of the side's constraints with `constraint`: the histories of the side in which it holds.
    func admitting(_ constraint: TimeConstraint) throws -> [DistanceMatrix] {
        guard let solutions = network.adding([constraint]).exhaustiveSolutions() else { throw UndecidedSearch() }
        
        return solutions
    }
    
    // MARK: - Private
}
