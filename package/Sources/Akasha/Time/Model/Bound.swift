//
//  Bound.swift
//  Akasha
//

/// How far one point may lie after another, in granules of the reference calendar's last unit: at most `value`, or
/// less than it where `isStrict`. Instants are real, so a bound may be strict, as a granule ends just before the next
/// begins.
struct Bound: Equatable {
    // MARK: - Property
    let value: Int
    let isStrict: Bool
    
    /// Whether a point may lie this far after itself: below zero the bounds round a cycle leave no placement.
    var isSatisfiable: Bool {
        value > 0 || value == 0 && !isStrict
    }
    
    /// The same bound with the points swapped: the least one point lies after another as the most the other lies
    /// after it, and back.
    var negated: Bound {
        Bound(-value, isStrict: isStrict)
    }
    
    // MARK: - Initializer
    init(_ value: Int, isStrict: Bool = false) {
        self.value = value
        self.isStrict = isStrict
    }
    
    /// The integer bound as a least where `isLeast`, and as a most elsewhere. Past `Int`'s range on the side it bounds
    /// it is no bound, `nil`; past it on the other side it is held at `Int`'s end there, strict, which every value
    /// still meets, as `DistanceBounds.sum` holds a path below `Int`'s range.
    init?(_ bound: IntegerBound, isLeast: Bool) {
        if let value = bound.value.intValue {
            self.init(value, isStrict: bound.isStrict)
            return
        }
        
        let isAbove = bound.value.signum > 0
        guard isAbove == isLeast else { return nil }
        
        self.init(isAbove ? Int.max : Int.min, isStrict: true)
    }
    
    // MARK: - Public
    /// Whether it allows less than `other`, which is unbounded where `nil`.
    func isTighter(than other: Bound?) -> Bool {
        guard let other else { return true }
        
        return value < other.value || value == other.value && isStrict && !other.isStrict
    }
    
    /// A bound looser than this one and tighter than `outer`: its value halfway between theirs, or where `outer` is
    /// `nil`, moved up by its distance from zero and at least one. This one where none lies between or it overflows.
    func halfway(to outer: Bound?) -> Bound {
        let step = outer.map { $0.value / 2 - value / 2 } ?? max(1, Int(clamping: value.magnitude))
        let (value, overflow) = value.addingReportingOverflow(step)
        let halfway = Bound(value)
        guard !overflow, isTighter(than: halfway), halfway.isTighter(than: outer) else { return self }
        
        return halfway
    }
    
    /// The bound over two steps, one after the other.
    func adding(_ other: Bound) throws(TimeOverflow) -> Bound {
        Bound(try value.adding(other.value), isStrict: isStrict || other.isStrict)
    }
    
    // MARK: - Private
}
