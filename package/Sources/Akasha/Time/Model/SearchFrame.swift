//
//  SearchFrame.swift
//  Akasha
//

/// A choice `ComponentNetwork`'s search branches on, as it holds it while it searches under one child: the children
/// in the order tried, the branches those tried failed by, and the points the network, the search's `ChoiceAgenda` and
/// its `TrailedChoices` return to once that child is searched.
struct SearchFrame {
    // MARK: - Property
    /// The children, in the order tried.
    let disjuncts: [TimeFormula]
    /// The choice the search began with that it comes from.
    let origin: Int
    /// The point the open choices return to once a child is searched: the choices left beside it, as last checked.
    let left: (trail: Int, slots: Int, checked: Int?)
    /// The point the agenda returns to once a child is searched, the choices of `left` tracked.
    let tracked: (tracked: Int, registered: Int)
    /// The point the network returns to once the child searched now is done; `nil` before the first is settled.
    var mark: SettledNetwork.SettledMark?
    /// The branches above it that the choice was derived from, or that a child tried failed by.
    private(set) var levels: DecisionLevels
    private var next = 0
    
    // MARK: - Initializer
    init(
        disjuncts: [TimeFormula],
        levels: DecisionLevels,
        origin: Int,
        left: (trail: Int, slots: Int, checked: Int?),
        tracked: (tracked: Int, registered: Int)
    ) {
        self.disjuncts = disjuncts
        self.levels = levels
        self.origin = origin
        self.left = left
        self.tracked = tracked
    }
    
    // MARK: - Public
    /// The next child to try; `nil` once every child is tried.
    mutating func advance() -> TimeFormula? {
        guard next < disjuncts.count else { return nil }
        
        next += 1
        
        return disjuncts[next - 1]
    }
    
    /// Records that the child searched now leaves no placement, derived from the branches at `levels`, this one being
    /// at `level`.
    mutating func fail(by levels: DecisionLevels, at level: Int) {
        self.levels.formUnion(levels.removing(level))
    }
    
    // MARK: - Private
}
