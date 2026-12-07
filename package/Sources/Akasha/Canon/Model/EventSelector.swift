//
//  EventSelector.swift
//  Akasha
//

/// An event selector: the events every field it holds picks, `entity` each that names the entity (`Event.names`),
/// `place` each with a place reference to a place the given one contains, and `during` each whose start the time
/// allows.
/// A `learns` effect's `of` and a question's `select` hold one.
struct EventSelector: Equatable {
    // MARK: - Property
    let entity: String?
    let place: String?
    let during: Time?
    
    /// Whether it holds none of its fields.
    var isEmpty: Bool {
        entity == nil && place == nil && during == nil
    }
    
    /// Whether it picks an event by where the event lies, which may differ between histories.
    var readsHistories: Bool {
        place != nil || during != nil
    }
    
    // MARK: - Initializer
    /// An object holding at least one of its fields and no other member, else `"form"` at it where it holds none.
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let selector = EventSelector(reading: &object, reader: reader)
        object.close(in: reader)
        guard let selector else { return nil }
        guard !selector.isEmpty else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        self = selector
    }
    
    /// Its fields read from `object`, which may hold members of another form beside them; `nil` where one it holds is
    /// not of its form.
    init?(reading object: inout FieldObject, reader: FormReader) {
        let entityField = object.field("entity")
        let placeField = object.field("place")
        let duringField = object.field("during")
        let entity = reader.id(entityField, of: .entity)
        let place = reader.id(placeField, of: .place)
        let during = Time(duringField, reader: reader)
        guard
            entityField == nil || entity != nil,
            placeField == nil || place != nil,
            duringField == nil || during != nil
        else {
            return nil
        }
        
        self.entity = entity
        self.place = place
        self.during = during
    }
    
    // MARK: - Public
    // MARK: - Private
}
