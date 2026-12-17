//
//  DistanceRange.swift
//  Akasha
//

/// How far one point lies after another over the histories the records allow, as a length is written: `least` the
/// greatest number no distance is below and `most` the least none is above, each strict where no history reaches it,
/// `nil` where unbounded on that side.
struct DistanceRange: Equatable {
    // MARK: - Property
    let least: Bound?
    let most: Bound?
    
    /// The members of a length as JSON.
    var members: [JSONMember] {
        [JSONMember(name: "least", value: Self.json(of: least)), JSONMember(name: "most", value: Self.json(of: most))]
    }
    
    // MARK: - Initializer
    init(least: Bound?, most: Bound?) {
        self.least = least
        self.most = most
    }
    
    // MARK: - Public
    /// The range holding both, over histories of either.
    func joined(with other: DistanceRange) -> DistanceRange {
        let least = least.flatMap { own in other.least.map { isBelow($0, own) ? $0 : own } }
        let most = most.flatMap { own in other.most.map { own.isTighter(than: $0) ? $0 : own } }
        
        return DistanceRange(least: least, most: most)
    }
    
    /// The range within both, each side the tighter of theirs.
    func intersected(with other: DistanceRange) -> DistanceRange {
        let least = [least, other.least].compactMap { $0 }.max { isBelow($0, $1) }
        let most = [most, other.most].compactMap { $0 }.min { $0.isTighter(than: $1) }
        
        return DistanceRange(least: least, most: most)
    }
    
    /// How far a point lies after another, where this is how far the first lies after some point and `other` how far
    /// the second does, each anywhere within its range whatever the other's distance; unbounded on a side past `Int`'s
    /// range.
    func subtracting(_ other: DistanceRange) -> DistanceRange {
        let least = least.flatMap { own in
            other.most.flatMap { most in
                (try? own.value.subtracting(most.value)).map { Bound($0, isStrict: own.isStrict || most.isStrict) }
            }
        }
        let most = most.flatMap { own in
            other.least.flatMap { least in
                (try? own.value.subtracting(least.value)).map { Bound($0, isStrict: own.isStrict || least.isStrict) }
            }
        }
        
        return DistanceRange(least: least, most: most)
    }
    
    // MARK: - Private
    private static func json(of bound: Bound?) -> JSONValue {
        guard let bound else { return .null }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "value", value: JSONValue(bound.value)),
            JSONMember(name: "strict", value: .bool(bound.isStrict))
        ]))
    }
    
    /// A least bound allows less than another where its value is lower, or equal and not strict.
    private func isBelow(_ bound: Bound, _ other: Bound) -> Bool {
        bound.value < other.value || bound.value == other.value && !bound.isStrict && other.isStrict
    }
}
