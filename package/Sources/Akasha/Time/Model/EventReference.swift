//
//  EventReference.swift
//  Akasha
//

/// A reference to an entity in an event: an entry of `participants`, `involves` or `uses`, an effect's entity, a
/// `learns` effect's `from`. Without `stage`, where the event holds no single start or stop of the entity, it means a
/// stage that holds the event, or for a `participants` entry its presence, `from` to `to`. `field` is the JSON Pointer
/// of the reference in the event's record, which names the stage it means where it may mean more than one.
struct EventReference {
    // MARK: - Property
    let entity: String
    let stage: String?
    let event: String
    let field: JSONPointer
    let from: Int
    let to: Int
    
    // MARK: - Initializer
    init(entity: String, stage: String?, event: String, field: JSONPointer, from: Int, to: Int) {
        self.entity = entity
        self.stage = stage
        self.event = event
        self.field = field
        self.from = from
        self.to = to
    }
    
    // MARK: - Public
    // MARK: - Private
}
