//
//  DistanceIncumbent.swift
//  Akasha
//

/// The range of how far one node lies after another over the solutions a branch and bound search has visited, each as
/// `restriction` gives it. A solution below a branch is tightened from the branch's bounds and restricting it only
/// tightens it more, so a branch whose bounds the range covers holds none that widens it.
struct DistanceIncumbent {
    // MARK: - Property
    let from: Int
    let to: Int
    let restriction: SolutionRestriction
    /// The range so far; `nil` where no solution is joined yet.
    private(set) var range: DistanceRange?
    
    // MARK: - Initializer
    init(from: Int, to: Int, restriction: SolutionRestriction, range: DistanceRange?) {
        self.from = from
        self.to = to
        self.restriction = restriction
        self.range = range
    }
    
    // MARK: - Public
    /// Whether the range holds every distance the bounds allow.
    func covers(_ bounds: DistanceMatrix) -> Bool {
        guard let range else { return false }
        
        return range.joined(with: bounds.distance(from: from, to: to)) == range
    }
    
    // Joins the solution, as `restriction` gives it, into the range.
    mutating func include(_ solution: SettledNetwork) {
        guard !covers(solution.matrix) else { return }
        
        for restricted in restriction.restricting(solution) {
            let distance = restricted.distance(from: from, to: to)
            range = range?.joined(with: distance) ?? distance
        }
    }
    
    // MARK: - Private
}
