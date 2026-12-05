//
//  Stay.swift
//  Akasha
//

/// A stay (AKASHA-11, Whereabouts in one history): a stage of `entity` at `place` from the node `from` to the node
/// `to`, by one participant entry of an event over its presence, or by one `location` effect at the event's end.
struct Stay {
    // MARK: - Property
    let entity: String
    /// The stage the entry or effect names, where it names one.
    let stage: String?
    let event: String
    let place: String
    let from: Int
    let to: Int
    /// The `means` of the `location` effect that gives it; `nil` for an entry's stay.
    let means: String?
    let isLocation: Bool
    /// Whether the `location` effect that gives it has `way`, an explained move (AKASHA-11, Whereabouts in one
    /// history).
    let isExplained: Bool
    
    // MARK: - Initializer
    init(
        entity: String,
        stage: String?,
        event: String,
        place: String,
        from: Int,
        to: Int,
        means: String?,
        isLocation: Bool,
        isExplained: Bool
    ) {
        self.entity = entity
        self.stage = stage
        self.event = event
        self.place = place
        self.from = from
        self.to = to
        self.means = means
        self.isLocation = isLocation
        self.isExplained = isExplained
    }
    
    // MARK: - Public
    // MARK: - Private
}
