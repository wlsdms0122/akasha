//
//  Rule.swift
//  Akasha
//

/// A record of type `rule`: a rule of the world in the author's words, which Akasha does not read (AKASHA-5).
struct Rule: Equatable {
    // MARK: - Property
    let text: String
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        guard let text = reader.string(object.required("text", in: reader)) else { return nil }
        
        self.text = text
    }
    
    // MARK: - Public
    // MARK: - Private
}
