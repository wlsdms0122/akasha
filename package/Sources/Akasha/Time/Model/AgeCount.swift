//
//  AgeCount.swift
//  Akasha
//

/// How a calendar counts ages, from a base: the stage's personal origin, or with `age` the start of the granule of
/// `granularity` that holds it. As every granule of that unit is alike, a point a whole number of lengths after the
/// base starts one, so a point lies at or after it exactly where the start of the granule holding the point does.
struct AgeCount {
    // MARK: - Property
    /// L: the length of every granule of the calendar's first unit.
    let length: BigInteger
    /// The age in the first granule; 0 without `age`.
    let first: BigInteger
    /// The granules of `age`'s unit; `nil` without `age`, where ages are counted from the personal origin.
    let granularity: Granularity?
    /// The node of the calendar's start, which `granularity`'s starts are placed from.
    let calendarOrigin: Int
    
    // MARK: - Initializer
    init(length: BigInteger, first: BigInteger, granularity: Granularity?, calendarOrigin: Int) {
        self.length = length
        self.first = first
        self.granularity = granularity
        self.calendarOrigin = calendarOrigin
    }
    
    // MARK: - Public
    /// The distances after the base at which an entity is `age`: from n lengths up to, not including, n + 1. `nil`
    /// where `age` is below `first`, which no point has.
    func distances(at age: BigInteger) -> Range<BigInteger>? {
        let count = age - first
        guard count >= 0 else { return nil }
        
        let least = count * length
        
        return least..<least + length
    }
    
    // MARK: - Private
}
