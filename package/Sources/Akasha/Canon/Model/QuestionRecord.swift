//
//  QuestionRecord.swift
//  Akasha
//

/// A record of type `question`: a question the author has left unanswered, about the records `about` names.
struct QuestionRecord: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""question": <string>, a question the author has left unanswered"#,
        #""about": [<id>], the records it is about"#
    ]
    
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
