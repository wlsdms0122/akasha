//
//  KnowingWay.swift
//  Akasha
//

/// A way or a stop of an entity knowing an event or a proposition that one event's record gives (AKASHA-4, Ways of
/// knowing): the entity and the stage its reference names, the way's name, `learns` for a stop, the event that gives
/// it, what it is of, and that proposition as the record writes it, where it is of one.
struct KnowingWay: Equatable {
    // MARK: - Property
    let entity: String
    let stage: String?
    let name: KnowingWayName
    let isStop: Bool
    let event: String
    let learning: Learning
    let written: JSONValue?
    
    // MARK: - Initializer
    init(
        entity: String,
        stage: String?,
        name: KnowingWayName,
        isStop: Bool = false,
        event: String,
        learning: Learning,
        written: JSONValue? = nil
    ) {
        self.entity = entity
        self.stage = stage
        self.name = name
        self.isStop = isStop
        self.event = event
        self.learning = learning
        self.written = written
    }
    
    // MARK: - Public
    // MARK: - Private
}
