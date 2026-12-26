//
//  RecordTime.swift
//  Akasha
//

/// What one record gives the time phase: its time constraints, the values that make them as a time refusal quotes
/// them, and the points they place.
struct RecordTime {
    // MARK: - Property
    let id: String
    let constrainingValues: JSONObject
    let points: [TimePoint]
    /// Its constraints, with the readings no record asks for left open (`DeferredReadings`).
    let constraints: [TimeConstraint]
    /// What closes those readings where no question asks for them either, in the histories of every record, or of any.
    let closing: [TimeConstraint]
    
    /// All that the record gives beside no question.
    var closed: [TimeConstraint] {
        constraints + closing
    }
    
    // MARK: - Initializer
    init(
        id: String,
        constrainingValues: JSONObject,
        points: [TimePoint],
        constraints: [TimeConstraint],
        closing: [TimeConstraint] = []
    ) {
        self.id = id
        self.constrainingValues = constrainingValues
        self.points = points
        self.constraints = constraints
        self.closing = closing
    }
    
    // MARK: - Public
    /// The same with `closing`.
    func closed(by closing: [TimeConstraint]) -> RecordTime {
        RecordTime(
            id: id,
            constrainingValues: constrainingValues,
            points: points,
            constraints: constraints,
            closing: closing
        )
    }
    
    // MARK: - Private
}
