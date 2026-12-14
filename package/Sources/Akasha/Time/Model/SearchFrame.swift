//
//  SearchFrame.swift
//  Akasha
//

/// A choice `ComponentNetwork`'s search branches on, as it holds it while it searches under one child: the children
/// in the order tried, the choices left beside it, and the point the network returns to once that child is searched.
struct SearchFrame {
    // MARK: - Property
    /// The children, in the order tried.
    let disjuncts: [TimeFormula]
    /// The choices left beside it.
    let rest: [SearchChoice]
    /// The point the network returns to once the child searched now is done; `nil` before the first is settled.
    var mark: (matrix: (changed: Int, isExact: Bool), rounded: [TimeAtom], lattices: [Int: [[Int]: [Int]]])?
    private var next = 0
    
    // MARK: - Initializer
    init(disjuncts: [TimeFormula], rest: [SearchChoice]) {
        self.disjuncts = disjuncts
        self.rest = rest
    }
    
    // MARK: - Public
    /// The next child to try; `nil` once every child is tried.
    mutating func advance() -> TimeFormula? {
        guard next < disjuncts.count else { return nil }
        
        next += 1
        
        return disjuncts[next - 1]
    }
    
    // MARK: - Private
}
