//
//  RecordTime.swift
//  Akasha
//

/// What one record gives the time phase: its time constraints, the values that make them as a time refusal quotes
/// them, and the points they place (AKASHA-1, Refusals).
struct RecordTime {
    // MARK: - Property
    let id: String
    let constrainingValues: JSONObject
    let points: [TimePoint]
    let constraints: [TimeConstraint]
    
    // MARK: - Initializer
    init(id: String, constrainingValues: JSONObject, points: [TimePoint], constraints: [TimeConstraint]) {
        self.id = id
        self.constrainingValues = constrainingValues
        self.points = points
        self.constraints = constraints
    }
    
    // MARK: - Public
    // MARK: - Private
}
