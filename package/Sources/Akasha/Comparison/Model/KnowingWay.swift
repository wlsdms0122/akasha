//
//  KnowingWay.swift
//  Akasha
//

/// A way or a stop of an entity knowing an event or a proposition that one event's record gives: the entity and the
/// stage its reference names, the way's name, `learns` for a stop, the event that gives it, the reference as a JSON
/// Pointer within the event's record, what it is of, that proposition as the record writes it, where it is of one, and
/// the index of the `learns` effect that gives it in the event's `effects`, where one does.
struct KnowingWay: Equatable {
    // MARK: - Property
    let entity: String
    let stage: String?
    let name: KnowingWayName
    let isStop: Bool
    let event: String
    let field: JSONPointer
    let learning: Learning
    let written: JSONValue?
    let effect: Int?
    
    // MARK: - Initializer
    init(
        entity: String,
        stage: String?,
        name: KnowingWayName,
        isStop: Bool = false,
        event: String,
        field: JSONPointer,
        learning: Learning,
        written: JSONValue? = nil,
        effect: Int? = nil
    ) {
        self.entity = entity
        self.stage = stage
        self.name = name
        self.isStop = isStop
        self.event = event
        self.field = field
        self.learning = learning
        self.written = written
        self.effect = effect
    }
    
    // MARK: - Public
    // MARK: - Private
}
