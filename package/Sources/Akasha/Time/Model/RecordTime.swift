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
    /// Those of `constraints` that hold of its points in every history, whether the record is read or left out.
    let invariants: [TimeConstraint]
    /// `constraints` with the branch each is read in, and those of `closing`.
    private let branchedConstraints: [BranchedConstraint]
    private let branchedClosing: [BranchedConstraint]
    private let branchedInvariants: [BranchedConstraint]
    
    /// All that the record gives beside no question.
    var closed: [TimeConstraint] {
        constraints + closing
    }
    
    /// The branches some of these are read in.
    var branches: Set<String> {
        Set((branchedConstraints + branchedClosing).compactMap(\.branch))
    }
    
    // MARK: - Initializer
    init(
        id: String,
        constrainingValues: JSONObject,
        points: [TimePoint],
        constraints: [BranchedConstraint],
        closing: [BranchedConstraint] = [],
        invariants: [BranchedConstraint] = []
    ) {
        self.id = id
        self.constrainingValues = constrainingValues
        self.points = points
        self.constraints = constraints.map(\.constraint)
        self.closing = closing.map(\.constraint)
        self.invariants = invariants.map(\.constraint)
        self.branchedConstraints = constraints
        self.branchedClosing = closing
        self.branchedInvariants = invariants
    }
    
    // MARK: - Public
    /// The same with `closing`.
    func closed(by closing: [BranchedConstraint]) -> RecordTime {
        RecordTime(
            id: id,
            constrainingValues: constrainingValues,
            points: points,
            constraints: branchedConstraints,
            closing: closing,
            invariants: branchedInvariants
        )
    }
    
    /// Those of `closed` that are read in the branch, or in none by itself.
    func closed(in branch: String) -> [TimeConstraint] {
        (branchedConstraints + branchedClosing)
            .filter { $0.branch == nil || $0.branch == branch }
            .map(\.constraint)
    }
    
    /// Those of `invariants` that are read in the branch, or in none by itself.
    func invariants(in branch: String) -> [TimeConstraint] {
        branchedInvariants.filter { $0.branch == nil || $0.branch == branch }.map(\.constraint)
    }
    
    /// The same record with `constraints` added, and each it holds as `transform` gives it.
    func adding(
        _ constraints: [BranchedConstraint],
        reading transform: (TimeConstraint) -> TimeConstraint
    ) -> RecordTime {
        RecordTime(
            id: id,
            constrainingValues: constrainingValues,
            points: points,
            constraints: (branchedConstraints + constraints).map { $0.map(transform) },
            invariants: branchedInvariants.map { $0.map(transform) }
        )
    }
    
    // MARK: - Private
}
