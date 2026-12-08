//
//  SolutionRestriction.swift
//  Akasha
//

/// Alternatives of differences a solution is held to: the solution tightened by each alternative that leaves it a
/// placement. An alternative holding an atom other than a difference, as `.never`, holds none.
struct SolutionRestriction {
    // MARK: - Property
    /// The restriction that holds each solution as it is.
    static let none = SolutionRestriction([[]])
    
    private let alternatives: [[TimeAtom]]
    
    /// The nodes its atoms read.
    var nodes: [Int] {
        alternatives.flatMap { $0.flatMap(\.nodes) }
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
    /// The solution under each alternative that leaves it a placement.
    func restricting(_ solution: DistanceMatrix) -> [DistanceMatrix] {
        alternatives.compactMap { atoms in
            var restricted = solution.unrecorded
            for case let .difference(from, to, most) in atoms {
                guard restricted.tighten(from: from, to: to, most) != .emptied else { return nil }
            }
            
            return restricted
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
