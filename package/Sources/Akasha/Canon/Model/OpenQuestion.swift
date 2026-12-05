//
//  OpenQuestion.swift
//  Akasha
//

/// A record of type `open`: a question the author has left undecided, about the records `about` names (AKASHA-5).
struct OpenQuestion: Equatable {
    // MARK: - Property
    let question: String
    let about: [String]
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let question = reader.string(object.required("question", in: reader))
        let about = reader.ids(object.required("about", in: reader), of: .record)
        guard let question, let about else { return nil }
        
        self.question = question
        self.about = about
    }
    
    // MARK: - Public
    // MARK: - Private
}
