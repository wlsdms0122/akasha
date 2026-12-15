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
    /// The bound over two steps: `nil` past `Int`'s range above, as no bound, and held at its least below it.
    static func sum(_ first: Bound, _ second: Bound) -> Bound? {
        let result = first.value.addingReportingOverflow(second.value)
        guard result.overflow else { return Bound(result.partialValue, isStrict: first.isStrict || second.isStrict) }
        
        return first.value < 0 ? Bound(Int.min, isStrict: true) : nil
    }
    
    /// The distance `to` lies after `from`, as a range.
    func distance(from: Int, to: Int) -> DistanceRange {
        let least = most(from: to, to: from).flatMap { bound in
            bound.value == Int.min ? nil : Bound(-bound.value, isStrict: bound.isStrict)
        }
        
        return DistanceRange(least: least, most: most(from: from, to: to))
    }
    
    /// Whether bounding `to` to lie at most `bound` after `from` leaves a placement: whether the cycle of the bound and
    /// the most `from` lies after `to` is satisfiable.
    func allows(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let back = most(from: to, to: from), let cycle = Self.sum(bound, back) else { return true }
        
        return cycle.isSatisfiable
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
            let back = most(from: second.to, to: first.from),
            let head = Self.sum(first.most, join),
            let through = Self.sum(head, second.most),
            let cycle = Self.sum(through, back)
        else {
            return true
        }
        
        return cycle.isSatisfiable
    }
    
    /// Whether every placement within the bounds already lies within `bound`, so that tightening by it changes nothing.
    func entails(from: Int, to: Int, _ bound: Bound) -> Bool {
        guard let most = most(from: from, to: to) else { return false }
        
        return !bound.isTighter(than: most)
    }
    
    // MARK: - Private
}
