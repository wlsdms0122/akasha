//
//  LivedStretch.swift
//  Akasha
//

/// The presence of a participant entry with `lived`: over it the personal time of the stage the entry means grows by a
/// length the span lasts, and inside it lies between its values at the presence's start and end. `pick` is the stage
/// the entry means.
struct LivedStretch: Equatable {
    // MARK: - Property
    let event: String
    /// The entry's index in the event's `participants`.
    let entry: Int
    /// The presence's start and end.
    let start: Int
    let end: Int
    let span: SpanRange
    /// Among the stages the entry may mean, in the order of `StageMap.stages(meant:stage:at:)`.
    let pick: StagePick
    
    // MARK: - Initializer
    init(event: String, entry: Int, start: Int, end: Int, span: SpanRange, pick: StagePick) {
        self.event = event
        self.entry = entry
        self.start = start
        self.end = end
        self.span = span
        self.pick = pick
    }
    
    // MARK: - Public
    // MARK: - Private
}
