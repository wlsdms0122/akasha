//
//  EventReference.swift
//  Akasha
//

/// A reference to an entity in an event: an entry of `participants`, `involves` or `uses`, an effect's entity, a
/// `learns` effect's `from`. Without `stage`, where the event holds no single start or stop of the entity, it means a
/// stage that holds the event, or for a `participants` entry its presence, `from` to `to`. `field` is the JSON Pointer
/// of the reference in the event's record, which names the stage it means where it may mean more than one.
struct EventReference: Equatable {
    // MARK: - Property
    let entity: String
    let stage: String?
    let event: String
    let field: JSONPointer
    let from: Int
    let to: Int
    /// Whether it is of an effect with `lasts`, whose lapse is read from what the reference reads.
    let hasLapse: Bool
    
    // MARK: - Initializer
    init(
        entity: String,
        stage: String?,
        event: String,
        field: JSONPointer,
        from: Int,
        to: Int,
        hasLapse: Bool = false
    ) {
        self.entity = entity
        self.stage = stage
        self.event = event
        self.field = field
        self.from = from
        self.to = to
        self.hasLapse = hasLapse
    }
    
    /// The reference of the entry at `index` of the event's `participants`, over its presence.
    init(_ participant: Participant, at index: Int, in event: String, table: PointTable) {
        self.init(
            entity: participant.entity,
            stage: participant.stage,
            event: event,
            field: JSONPointer().appending("participants").appending(index),
            from: table.node(participant.from == nil ? .event(event, .start) : .entry(event, index: index, .start)),
            to: table.node(participant.to == nil ? .event(event, .end) : .entry(event, index: index, .end))
        )
    }
    
    /// The reference to the entity of the event's effect at `index`, over the event.
    init(
        entity: String,
        stage: String?,
        effect index: Int,
        in event: String,
        table: PointTable,
        hasLapse: Bool = false
    ) {
        self.init(
            entity: entity,
            stage: stage,
            event: event,
            field: JSONPointer().appending("effects").appending(index),
            from: table.node(.event(event, .start)),
            to: table.node(.event(event, .end)),
            hasLapse: hasLapse
        )
    }
    
    // MARK: - Public
    // MARK: - Private
}
