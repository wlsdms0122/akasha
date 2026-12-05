//
//  PointMove.swift
//  Akasha
//

/// One point of a moved event (AKASHA-1, Acceptance): its range before, written on the calendar before, its range
/// after, and how they differ, `nil` where they do not.
struct PointMove: Equatable, Sendable {
    // MARK: - Property
    let old: JSONValue
    let new: JSONValue
    let change: RangeChange?
    
    var json: JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "old", value: old),
            JSONMember(name: "new", value: new),
            JSONMember(name: "change", value: JSONValue(change?.rawValue))
        ]))
    }
    
    // MARK: - Initializer
    init(old: JSONValue, new: JSONValue, change: RangeChange?) {
        self.old = old
        self.new = new
        self.change = change
    }
    
    // MARK: - Public
    // MARK: - Private
}
