//
//  PointRange.swift
//  Akasha
//

/// A point a record of a minimal conflicting set places, and the range the rest of the set allows it.
struct PointRange: Sendable {
    // MARK: - Property
    let point: TimePoint
    let allows: TimeRange
    
    var json: JSONValue {
        let members = [JSONMember(name: "point", value: point.json), JSONMember(name: "allows", value: allows.json)]
        
        return .object(JSONObject(distinct: members))
    }
    
    // MARK: - Initializer
    init(point: TimePoint, allows: TimeRange) {
        self.point = point
        self.allows = allows
    }
    
    // MARK: - Public
    // MARK: - Private
}
