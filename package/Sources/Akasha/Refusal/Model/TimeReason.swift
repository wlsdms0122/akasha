//
//  TimeReason.swift
//  Akasha
//

struct TimeReason: StageReason {
    // MARK: - Property
    // A record of the minimal conflicting set.
    let id: String
    // From a JSON Pointer within the record to the value there, as the record writes it, for each value of the
    // record that makes a time constraint.
    let says: JSONObject
    // One for each point those constraints place, in the order of AKASHA-1, Refusals.
    let points: [PointRange]
    
    var members: [JSONMember] {
        [
            JSONMember(name: "id", value: .string(id)),
            JSONMember(name: "says", value: .object(says)),
            JSONMember(name: "points", value: .array(points.map(\.json)))
        ]
    }
    
    // MARK: - Initializer
    init(id: String, says: JSONObject, points: [PointRange]) {
        let order = ReasonOrder()
        
        self.id = id
        self.says = says
        self.points = points.sorted { order.precedes($0.point.key, $1.point.key) }
    }
    
    // MARK: - Lifecycle
    static func == (lhs: TimeReason, rhs: TimeReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    // MARK: - Private
}
