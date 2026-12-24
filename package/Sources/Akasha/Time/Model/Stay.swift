//
//  Stay.swift
//  Akasha
//

/// A stay: a stage of `entity` at `place` from the node `from` to the node `to`, by one participant entry of an event
/// over its presence, or by one `location` effect at the event's end.
struct Stay {
    // MARK: - Property
    /// The entry's or the effect's reference to the entity, over the presence or, for an effect, over the event.
    let reference: EventReference
    let place: String
    let from: Int
    let to: Int
    /// The `means` of the `location` effect that gives it; `nil` for an entry's stay.
    let means: CodePointString?
    let isLocation: Bool
    /// Whether the `location` effect that gives it has `way`, an explained move.
    let isExplained: Bool
    
    var entity: String {
        reference.entity
    }
    
    var event: String {
        reference.event
    }
    
    // MARK: - Initializer
    init(
        reference: EventReference,
        place: String,
        from: Int,
        to: Int,
        means: CodePointString?,
        isLocation: Bool,
        isExplained: Bool
    ) {
        self.reference = reference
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
