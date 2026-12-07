//
//  Mark.swift
//  Akasha
//

/// A point a question adds to the histories while it is answered, placed as the start of an event of its own: a mark of
/// the input's view, or the instants a time allows where `age` or `where` is asked at a time.
struct Mark {
    // MARK: - Property
    /// The name the input gives it, empty for the instants of a time `age` or `where` is asked at.
    let name: String
    /// The id of its event, of the id grammar and of no record of the world.
    let id: String
    /// Its time as written, whose anchors may name the marks of the view.
    let time: JSONValue
    /// The recurrence it is an occurrence of.
    let occurrenceOf: String?
    
    // MARK: - Initializer
    init(name: String, id: String, time: JSONValue, occurrenceOf: String?) {
        self.name = name
        self.id = id
        self.time = time
        self.occurrenceOf = occurrenceOf
    }
    
    // MARK: - Public
    // MARK: - Private
}
