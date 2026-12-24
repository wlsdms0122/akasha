//
//  GroundReading.swift
//  Akasha
//

/// A reading of an `open` item's grounds: a thing and its values over the histories of one side.
struct GroundReading: Equatable {
    // MARK: - Property
    let thing: JSONValue
    let values: JSONValue
    /// The thing as JSON text in the compact form, by which readings are ordered and the two sides matched.
    let key: CodePointString
    
    var json: JSONValue {
        .object(JSONObject(distinct: [JSONMember(name: "of", value: thing), JSONMember(name: "values", value: values)]))
    }
    
    // MARK: - Initializer
    init(thing: JSONValue, values: JSONValue) {
        self.thing = thing
        self.values = values
        self.key = CodePointString(JSONWriter(form: .compact).write(thing))
    }
    
    // MARK: - Public
    // MARK: - Private
}
