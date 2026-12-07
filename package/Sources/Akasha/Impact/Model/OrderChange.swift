//
//  OrderChange.swift
//  Akasha
//

/// An entry of an impact's `order`: a pair of events, written `a` and `b`, `a` the one with the lesser id, with their
/// order before the batch, `nil` where either is added, and after it.
struct OrderChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"a": <event id>, "b": <event id>, "old": "before" | "after" | "open" | null, "#
        + #""new": "before" | "after" | "open"}"#
    static let fields = [
        "a, b: the two events, a the one with the lesser id",
        #"old, new: their order before, null where either is added, and after: "before" where a ends no later "#
            + #"than b starts in every history, "after" where b ends no later than a starts in every history, "open" "#
            + "otherwise"
    ]
    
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
