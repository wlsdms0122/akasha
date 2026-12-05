//
//  OrderChange.swift
//  Akasha
//

/// An entry of an impact's `order`: a pair of events, written `a` and `b`, `a` the one with the lesser id, with their
/// order before the batch, `nil` where either is added, and after it (AKASHA-1, Acceptance).
struct OrderChange: Equatable, Sendable {
    // MARK: - Property
    let first: String
    let second: String
    let old: EventOrder?
    let new: EventOrder
    
    var json: JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "a", value: .string(first)),
            JSONMember(name: "b", value: .string(second)),
            JSONMember(name: "old", value: JSONValue(old?.rawValue)),
            JSONMember(name: "new", value: .string(new.rawValue))
        ]))
    }
    
    // MARK: - Initializer
    init(first: String, second: String, old: EventOrder?, new: EventOrder) {
        self.first = first
        self.second = second
        self.old = old
        self.new = new
    }
    
    // MARK: - Public
    // MARK: - Private
}
