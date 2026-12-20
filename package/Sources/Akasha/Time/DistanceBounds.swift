//
//  DistanceBounds.swift
//  Akasha
//

/// Bounds on how far each node lies after another that hold in every placement, closed over every path, so that a
/// condition they rule out or entail is read from the bounds between its own nodes.
protocol DistanceBounds {
    /// The most `to` lies after `from`; `nil` where nothing bounds it.
    func most(from: Int, to: Int) -> Bound?
}

extension DistanceBounds {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// The distance `to` lies after `from`, as a range.
    func distance(from: Int, to: Int) -> DistanceRange {
        DistanceRange(least: most(from: to, to: from)?.negated, most: most(from: from, to: to))
    }
    
    /// Whether bounding `to` to lie at most `bound` after `from` leaves a placement: whether the cycle of the bound and
    /// the most `from` lies after `to` is satisfiable.
    func allows(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let back = most(from: to, to: from) else { return true }
        
        return bound.adding(back).isSatisfiable
    }
    
    /// Whether bounding both differences, each `to` at most `most` after `from`, leaves a placement as far as the cycle
    /// through both shows: the cycle of the two bounds and the tightest paths joining the end of each to the start of
    /// the other is satisfiable. Where each is allowed alone, this is whether the second is allowed after tightening by
    /// the first.
    func allows(
        _ first: (from: Int, to: Int, most: Bound),
        and second: (from: Int, to: Int, most: Bound)
    ) -> Bool {
        guard
            let join = most(from: first.to, to: second.from),
            let back = most(from: second.to, to: first.from)
        else {
            return true
        }
        
        return first.most.adding(join).adding(second.most).adding(back).isSatisfiable
    }
    
    /// Whether every placement within the bounds already lies within `bound`, so that tightening by it changes nothing.
    func entails(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let most = most(from: from, to: to) else { return false }
        
        return !bound.isTighter(than: most)
    }
    
    // MARK: - Private
}
