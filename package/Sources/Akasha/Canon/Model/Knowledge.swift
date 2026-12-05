//
//  Knowledge.swift
//  Akasha
//

/// What is known: an event, or a proposition (AKASHA-4), as a `knows` proposition's `event` or `that` and a `uses`
/// entry's `of` or `that` give it.
indirect enum Knowledge: Equatable {
    // MARK: - Property
    case event(String)
    case proposition(Proposition)
    
    // MARK: - Initializer
    /// Exactly one of `eventName` and `that`, else `"form"` at the object.
    init?(_ object: inout FieldObject, eventName: String, reader: FormReader) {
        let isEvent = object.holds(eventName)
        let event = reader.id(object.field(eventName), of: .event)
        let proposition = Proposition(object.field("that"), reader: reader)
        guard isEvent != object.holds("that") else {
            reader.report(.form, at: object.pointer)
            return nil
        }
        
        if let event {
            self = .event(event)
        } else if let proposition {
            self = .proposition(proposition)
        } else {
            return nil
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
