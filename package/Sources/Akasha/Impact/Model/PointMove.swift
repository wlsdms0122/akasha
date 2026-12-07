//
//  PointMove.swift
//  Akasha
//

/// One point of a moved event: its range before, written on the calendar before, its range after, and how they differ,
/// `nil` where they do not.
struct PointMove: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"old": <range>, "new": <range>, "change": "narrowed" | "widened" | "shifted" | null}"#
    static let fields = [
        "old, new: the point's range before, on the calendar before, and after",
        #"change: "narrowed" where the new range lies inside the old, "widened" where the old lies inside the new, "#
            + #""shifted" otherwise, null where they do not differ"#
    ]
    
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
