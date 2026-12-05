//
//  TimeRange.swift
//  Akasha
//

/// Where a point lies over the histories the records allow (AKASHA-8): each end a date of the reference calendar to
/// its last unit, or `nil` where it has none.
struct TimeRange: Sendable {
    // MARK: - Property
    let earliest: JSONObject?
    let latest: JSONObject?
    
    var json: JSONValue {
        let members = [
            JSONMember(name: "earliest", value: earliest.map { .object($0) } ?? .null),
            JSONMember(name: "latest", value: latest.map { .object($0) } ?? .null)
        ]
        
        return .object(JSONObject(distinct: members))
    }
    
    // MARK: - Initializer
    init(earliest: JSONObject?, latest: JSONObject?) {
        self.earliest = earliest
        self.latest = latest
    }
    
    // MARK: - Public
    // MARK: - Private
}
