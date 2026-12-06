//
//  RecordValue.swift
//  Akasha
//

/// A value of a record as the record writes it, by a JSON Pointer within the record: a change of a fluent a time
/// refusal names (AKASHA-1, Refusals).
struct RecordValue: Equatable, Sendable {
    // MARK: - Property
    let id: String
    let field: JSONPointer
    let value: JSONValue
    
    var json: JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "id", value: .string(id)),
            JSONMember(name: "field", value: .string(field.text)),
            JSONMember(name: "value", value: value)
        ]))
    }
    
    /// Its place among the values of a reading: by `id`, then by `field`, each in ascending code point order.
    var key: JSONValue {
        .array([.string(id), .string(field.text)])
    }
    
    // MARK: - Initializer
    init(id: String, field: JSONPointer, value: JSONValue) {
        self.id = id
        self.field = field
        self.value = value
    }
    
    // MARK: - Public
    // MARK: - Private
}
