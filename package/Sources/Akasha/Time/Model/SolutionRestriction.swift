//
//  SolutionRestriction.swift
//  Akasha
//

/// Alternatives of differences a solution is held to: the solution settled under each alternative that leaves it a
/// placement. An alternative holding an atom other than a difference, as `.never`, holds none.
struct SolutionRestriction {
    // MARK: - Property
    /// The restriction that holds each solution as it is.
    static let none = SolutionRestriction([[]])
    
    private let alternatives: [[TimeAtom]]
    
    /// The differences it holds each solution to, where it has one alternative alone.
    var conjunction: [TimeAtom]? {
        alternatives.count == 1 ? alternatives[0] : nil
    }
    
    /// The nodes its atoms read.
    var nodes: [Int] {
        alternatives.flatMap { $0.flatMap(\.nodes) }
    }
    
    /// The choice of its alternatives, each its differences together.
    var choice: SearchChoice {
        SearchChoice(alternatives.map { .conjunction($0.map(TimeFormula.atom)) }, isDefinition: false)
    }
    
    // MARK: - Initializer
    init(_ alternatives: [[TimeAtom]]) {
        self.alternatives = alternatives.filter { atoms in
            atoms.allSatisfy { atom in
                guard case .difference = atom else { return false }
                
                return true
            }
        }
    }
    
    // MARK: - Public
    /// The solution under each alternative that leaves it a placement. It has one itself, so an alternative of no atom
    /// leaves it as it is.
    func restricting(_ solution: SettledNetwork) -> [SettledNetwork] {
        alternatives.compactMap { atoms in
            let solution = solution.unrecorded
            guard !atoms.isEmpty else { return solution }
            guard var network = solution.settled(atoms) else { return nil }
            
            network.record()
            guard !network.isRefutedOnStarts() else { return nil }
            
            return network.unrecorded
        }
    }
    
    /// The restriction to one alternative of this and one of `other` together.
    func adding(_ other: SolutionRestriction) -> SolutionRestriction {
        SolutionRestriction(alternatives.flatMap { own in other.alternatives.map { own + $0 } })
    }
    
    /// The same restriction with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> SolutionRestriction {
        SolutionRestriction(alternatives.map { atoms in atoms.map { $0.renumbered(numbers) } })
    }
    
    // MARK: - Private
}
