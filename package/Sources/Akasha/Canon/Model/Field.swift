//
//  Field.swift
//  Akasha
//

/// A value of a record and the JSON Pointer to it within the record.
struct Field {
    // MARK: - Property
    let value: JSONValue
    let pointer: JSONPointer
    
    // MARK: - Initializer
    init(value: JSONValue, pointer: JSONPointer) {
        self.value = value
        self.pointer = pointer
    }
    
    // MARK: - Public
    // MARK: - Private
}
