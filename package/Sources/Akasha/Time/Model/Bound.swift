//
//  Bound.swift
//  Akasha
//

/// How far one point may lie after another, in granules of the reference calendar's last unit: at most `value`, or
/// less than it where `isStrict`. Instants are real, so a bound may be strict, as a granule ends just before the next
/// begins (AKASHA-3, Instants and granules).
struct Bound: Equatable {
    // MARK: - Property
    let value: Int
    let isStrict: Bool
    
    /// Whether a point may lie this far after itself: below zero the bounds round a cycle leave no placement.
    var isSatisfiable: Bool {
        value > 0 || value == 0 && !isStrict
    }
    
    // MARK: - Initializer
    init(_ value: Int, isStrict: Bool = false) {
        self.value = value
        self.isStrict = isStrict
    }
    
    // MARK: - Public
    /// Whether it allows less than `other`, which is unbounded where `nil`.
    func isTighter(than other: Bound?) -> Bool {
        guard let other else { return true }
        
        return value < other.value || value == other.value && isStrict && !other.isStrict
    }
    
    /// The bound over two steps, one after the other.
    func adding(_ other: Bound) throws(TimeOverflow) -> Bound {
        Bound(try value.adding(other.value), isStrict: isStrict || other.isStrict)
    }
    
    // MARK: - Private
}
