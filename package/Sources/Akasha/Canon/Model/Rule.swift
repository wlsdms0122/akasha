//
//  Rule.swift
//  Akasha
//

/// A record of type `rule`: a rule of the world in the author's words, which Akasha does not read.
struct Rule: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""text": <string>, a rule of the world in the author's words; Akasha does not read it"#
    ]
    /// Its fields Akasha computes nothing from, which are for people.
    static let unreadFields: Set<String> = ["text"]
    
    let text: String
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        guard let text = reader.string(object.required("text", in: reader)) else { return nil }
        
        self.text = text
    }
    
    // MARK: - Public
    // MARK: - Private
}
