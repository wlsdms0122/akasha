//
//  Mark.swift
//  Akasha
//

/// A point a question adds to the histories while it is answered (AKASHA-6, Marks), placed as the start of an event
/// of its own: a mark of `truth`, or the instants a time allows where `age` or `where` is asked at a time.
struct Mark {
    // MARK: - Property
    /// The id of its event, of the id grammar and of no record of the world.
    let id: String
    /// Its time, each `{"mark": <name>}` in it already written as the anchor of that mark's event.
    let time: JSONValue
    /// The recurrence it is an occurrence of.
    let occurrenceOf: String?
    
    // MARK: - Initializer
    init(id: String, time: JSONValue, occurrenceOf: String?) {
        self.id = id
        self.time = time
        self.occurrenceOf = occurrenceOf
    }
    
    // MARK: - Public
    // MARK: - Private
}
