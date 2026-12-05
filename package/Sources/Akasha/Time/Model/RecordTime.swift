//
//  RecordTime.swift
//  Akasha
//

/// What one record gives the time stage: its time constraints, the values that make them as a time refusal quotes
/// them, and the points they place (AKASHA-1, Refusals).
struct RecordTime {
    // MARK: - Property
    let id: String
    let says: JSONObject
    let points: [TimePoint]
    let constraints: [TimeConstraint]
    
    // MARK: - Initializer
    init(id: String, says: JSONObject, points: [TimePoint], constraints: [TimeConstraint]) {
        self.id = id
        self.says = says
        self.points = points
        self.constraints = constraints
    }
    
    // MARK: - Public
    // MARK: - Private
}
