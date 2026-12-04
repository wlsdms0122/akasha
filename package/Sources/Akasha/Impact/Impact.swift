//
//  Impact.swift
//  Akasha
//

// What differs between the world before a batch and the world after (AKASHA-1, Acceptance). Each part is its own
// property, so a part read from histories joins without touching the others.
struct Impact: Equatable, Sendable {
    // MARK: - Property
    // In ascending code point order of their ids.
    let records: [RecordChange]
    
    var json: JSONValue {
        .object(JSONObject(distinct: [JSONMember(name: "records", value: .array(records.map(\.json)))]))
    }
    
    // MARK: - Initializer
    init(records: [RecordChange]) {
        self.records = records
    }
    
    // MARK: - Lifecycle
    static func == (lhs: Impact, rhs: Impact) -> Bool {
        lhs.json == rhs.json
    }
    
    // MARK: - Public
    // MARK: - Private
}
