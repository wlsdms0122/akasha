//
//  DistanceRange.swift
//  Akasha
//

/// How far one point lies after another over the histories the records allow, as a length is written (AKASHA-8,
/// Ranges, lengths and ages): `least` the greatest number no distance is below and `most` the least none is above,
/// each strict where no history reaches it, `nil` where unbounded on that side.
struct DistanceRange: Equatable {
    // MARK: - Property
    let least: Bound?
    let most: Bound?
    
    /// The members of a length as AKASHA-8 writes it.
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
