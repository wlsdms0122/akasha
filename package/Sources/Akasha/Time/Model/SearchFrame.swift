//
//  SearchFrame.swift
//  Akasha
//

/// A choice `ComponentNetwork`'s search branches on, as it holds it while it searches under one child: the children
/// in the order tried, the choices left beside it as last checked, and the points the network and the search's
/// `ChoiceAgenda` return to once that child is searched.
struct SearchFrame {
    // MARK: - Property
    /// The children, in the order tried.
    let disjuncts: [TimeFormula]
    /// The choices left beside it, checked where the network stands before a child is settled.
    let rest: CheckedChoices
    /// The point the agenda returns to once a child is searched, the choices of `rest` tracked.
    let tracked: (tracked: Int, registered: Int)
    /// The point the network returns to once the child searched now is done; `nil` before the first is settled.
    var mark: SettledNetwork.SettledMark?
    private var next = 0
    
    // MARK: - Initializer
    init(disjuncts: [TimeFormula], rest: CheckedChoices, tracked: (tracked: Int, registered: Int)) {
        self.disjuncts = disjuncts
        self.rest = rest
        self.tracked = tracked
    }
    
    // MARK: - Public
    // The next child to try; `nil` once every child is tried.
    mutating func advance() -> TimeFormula? {
        guard next < disjuncts.count else { return nil }
        
        next += 1
        
        return disjuncts[next - 1]
    }
    
    // MARK: - Private
}
