//
//  AgeRange.swift
//  Akasha
//

/// An entity's ages at a point as AKASHA-8 writes them (Ranges, lengths and ages): the least and the most over the
/// histories in which it has one, `nil` where unbounded on that side.
struct AgeRange: Equatable {
    // MARK: - Property
    let least: Int?
    let most: Int?
    
    // MARK: - Initializer
    init(least: Int?, most: Int?) {
        self.least = least
        self.most = most
    }
    
    /// Ages at a point whose personal time is `personalTime` and whose distance after the base `count` counts from is
    /// `counted`: an age is `count`'s first age and the whole lengths in `counted`, and below a personal time of 0
    /// there is none. As `counted` is at least `personalTime` in each history, it is not below 0 where an age is.
    /// `nil` where personal time is below 0 in every history.
    init?(personalTime: DistanceRange, counted: DistanceRange, count: AgeCount) {
        guard !Self.isBelowOrigin(personalTime) else { return nil }
        
        let length = count.length
        let least = counted.least.map { max(0, $0.value.flooredDivision(by: length)) } ?? 0
        let most = counted.most.map { bound in
            let whole = bound.value.flooredDivision(by: length)
            
            return bound.isStrict && bound.value.isMultiple(of: length) ? whole - 1 : whole
        }
        self.init(least: try? least.adding(count.first), most: most.flatMap { try? $0.adding(count.first) })
    }
    
    /// Ages at a point whose personal time is `personalTime` in a world without a reference calendar, which counts
    /// none: unbounded on both sides (AKASHA-8, Time in propositions). `nil` where personal time is below 0 in every
    /// history.
    init?(uncountedAt personalTime: DistanceRange) {
        guard !Self.isBelowOrigin(personalTime) else { return nil }
        
        self.init(least: nil, most: nil)
    }
    
    // MARK: - Public
    /// As AKASHA-8 writes ages; `nil` is no ages, `null`.
    static func json(of ages: AgeRange?) -> JSONValue {
        guard let ages else { return .null }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "least", value: JSONValue(ages.least)),
            JSONMember(name: "most", value: JSONValue(ages.most))
        ]))
    }
    
    /// The ages holding both, over histories of either.
    func joined(with other: AgeRange) -> AgeRange {
        let least = least.flatMap { own in other.least.map { min(own, $0) } }
        let most = most.flatMap { own in other.most.map { max(own, $0) } }
        
        return AgeRange(least: least, most: most)
    }
    
    // MARK: - Private
    /// Whether personal time is below 0 in every history.
    private static func isBelowOrigin(_ personalTime: DistanceRange) -> Bool {
        guard let most = personalTime.most else { return false }
        
        return most.value < 0 || most.value == 0 && most.isStrict
    }
}
