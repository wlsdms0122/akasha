//
//  Recurrence.swift
//  Akasha
//

/// A record of type `recurrence`: something that happens again and again (AKASHA-5, Recurrences).
struct Recurrence: Equatable {
    // MARK: - Property
    let summary: String
    /// Where the first occurrence starts.
    let first: Time
    let every: SpanRange
    /// No occurrence starts after it.
    let until: Anchor?
    /// The branches it holds in, every branch where `nil` (AKASHA-9).
    let branches: [String]?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let summary = reader.string(object.required("summary", in: reader))
        // No partial date, as `CalendarValue.date` gives.
        let first = Time(object.required("first", in: reader), reader: reader, isPartialDateAllowed: false)
        let every = SpanRange(object.required("every", in: reader), reader: reader)
        let until = Anchor(object.field("until"), bareIdPoint: .start, reader: reader)
        let branches = reader.branches(object.field("branches"))
        guard reader.problemCount == start, let summary, let first, let every else { return nil }
        
        self.summary = summary
        self.first = first
        self.every = every
        self.until = until
        self.branches = branches
    }
    
    // MARK: - Public
    /// Whether it holds in `branch` (AKASHA-9, What holds in a branch).
    func holds(in branch: String) -> Bool {
        branches?.contains(branch) ?? true
    }
    
    // MARK: - Private
}
