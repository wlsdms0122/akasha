//
//  LivedStretch.swift
//  Akasha
//

/// The presence of a participant entry with `lived`: over it the personal time of the stage the entry means grows by a
/// length the span lasts, and inside it lies between its values at the presence's start and end. Where the entry may
/// mean more than one stage, `pick` is a node whose distance after node 0 names the stage it means: the i-th of
/// `stages` after i - 1 and at most i.
struct LivedStretch: Equatable {
    // MARK: - Property
    let event: String
    /// The entry's index in the event's `participants`.
    let entry: Int
    /// The presence's start and end.
    let start: Int
    let end: Int
    let span: SpanRange
    /// The stages the entry may mean, in the order of `StageMap.stages(meant:stage:at:)`.
    let stages: [StageKey]
    let pick: Int?
    
    // MARK: - Initializer
    init(event: String, entry: Int, start: Int, end: Int, span: SpanRange, stages: [StageKey], pick: Int?) {
        self.event = event
        self.entry = entry
        self.start = start
        self.end = end
        self.span = span
        self.stages = stages
        self.pick = pick
    }
    
    // MARK: - Public
    /// Where the entry means the stage: none where it may mean that stage alone.
    func picking(_ key: StageKey) -> [TimeAtom] {
        guard let pick, let index = stages.firstIndex(of: key) else { return [] }
        
        return [
            .difference(from: 0, to: pick, most: Bound(index + 1)),
            .difference(from: pick, to: 0, most: Bound(-index, isStrict: true))
        ]
    }
    
    /// Where the entry means another stage than `key`, one alternative for each; none where it may mean `key` alone.
    func missing(_ key: StageKey) -> [[TimeAtom]] {
        stages.filter { $0 != key }.map { picking($0) }
    }
    
    // MARK: - Private
}
