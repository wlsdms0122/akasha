//
//  Bound.swift
//  Akasha
//

/// How far one point may lie after another, in granules of the reference calendar's last unit: at most `value`, or
/// less than it where `isStrict`. Instants are real, so a bound may be strict, as a granule ends just before the next
/// begins.
struct Bound: Hashable {
    // MARK: - Property
    let value: BigInteger
    let isStrict: Bool
    
    /// Whether a point may lie this far after itself: below zero the bounds round a cycle leave no placement.
    var isSatisfiable: Bool {
        value > 0 || value == 0 && !isStrict
    }
    
    /// The most one point may lie after another, as the δ-rational it is at most.
    var limit: DeltaRational {
        DeltaRational(Rational(value), delta: isStrict ? -.one : .zero)
    }
    
    /// The same bound with the points swapped: the least one point lies after another as the most the other lies
    /// after it, and back.
    var negated: Bound {
        Bound(-value, isStrict: isStrict)
    }
    
    // MARK: - Initializer
    init(_ value: BigInteger, isStrict: Bool = false) {
        self.value = value
        self.isStrict = isStrict
    }
    
    init(_ bound: IntegerBound) {
        self.init(bound.value, isStrict: bound.isStrict)
    }
    
    // MARK: - Public
    /// Whether it allows less than `other`, which is unbounded where `nil`.
    func isTighter(than other: Bound?) -> Bool {
        guard let other else { return true }
        
        return value < other.value || value == other.value && isStrict && !other.isStrict
    }
    
    /// A bound looser than this one and tighter than `outer`: its value halfway between theirs, or where `outer` is
    /// `nil`, moved up by its distance from zero and at least one. This one where none lies between.
    func halfway(to outer: Bound?) -> Bound {
        let step = outer.map { $0.value / 2 - value / 2 } ?? max(1, value.magnitude)
        let halfway = Bound(value + step)
        guard isTighter(than: halfway), halfway.isTighter(than: outer) else { return self }
        
        return halfway
    }
    
    /// The bound over two steps, one after the other.
    func adding(_ other: Bound) -> Bound {
        Bound(value + other.value, isStrict: isStrict || other.isStrict)
    }
    
    // MARK: - Private
}
