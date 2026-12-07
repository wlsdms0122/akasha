//
//  Selection.swift
//  Akasha
//

/// A list question's `select`: the event selector its `entity`, `place` and `during` make, where it holds one, and
/// `type`, the kind of entry it keeps, where given.
struct Selection {
    // MARK: - Property
    let events: EventSelector?
    let type: String?
    
    /// Whether its pick of an entry may differ between histories.
    var readsHistories: Bool {
        events?.readsHistories ?? false
    }
    
    // MARK: - Initializer
    /// An object holding at least one of `type`, `entity`, `place` and `during` and no other member, else `"form"` at
    /// it where it holds none; `type` one of `types`, else `"form"` at it.
    init?(_ field: Field?, types: [String], reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        
        let typeField = object.field("type")
        let events = EventSelector(reading: &object, reader: reader)
        object.close(in: reader)
        var type: String?
        if let typeField {
            guard case let .string(text) = typeField.value, types.contains(text) else {
                reader.report(.form, at: typeField.pointer)
                return nil
            }
            
            type = text
        }
        guard let events else { return nil }
        guard type != nil || !events.isEmpty else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        self.events = events.isEmpty ? nil : events
        self.type = type
    }
    
    // MARK: - Public
    // MARK: - Private
}
