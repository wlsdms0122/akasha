//
//  OpenQuestionEntry.swift
//  Akasha
//

/// An open question: its kind, its key as the strings compared in turn, the elements of an array each one of them, the
/// proposition its key ends with where it does, as two written forms of one are one question, the entry as JSON, and
/// the events it names: a `time` question's event, a `source` question's event and the events of
/// its tellings and actings, and the events of a `route` question's stays.
struct OpenQuestionEntry: Equatable {
    // MARK: - Property
    let kind: OpenQuestionKind
    let key: [String]
    let proposition: Proposition?
    let json: JSONValue
    let events: [String]
    
    // MARK: - Initializer
    init(
        kind: OpenQuestionKind,
        key: [String],
        proposition: Proposition? = nil,
        json: JSONValue,
        events: [String] = []
    ) {
        self.kind = kind
        self.key = key
        self.proposition = proposition
        self.json = json
        self.events = events
    }
    
    // MARK: - Public
    /// Whether it has the kind and key of `other`, which makes the two one question.
    func isSame(as other: OpenQuestionEntry) -> Bool {
        var (own, others) = (key.map(CodePointString.init), other.key.map(CodePointString.init))
        if proposition != nil, other.proposition != nil {
            own.removeLast()
            others.removeLast()
        }
        
        return kind == other.kind && own == others && proposition == other.proposition
    }
    
    /// Whether it comes before `other`: by kind in the order of the table, then by key, field by field in ascending
    /// code point order.
    func precedes(_ other: OpenQuestionEntry) -> Bool {
        guard kind == other.kind else { return kind.rank < other.kind.rank }
        
        for (field, otherField) in zip(key, other.key) where !field.utf8.elementsEqual(otherField.utf8) {
            return field.utf8.lexicographicallyPrecedes(otherField.utf8)
        }
        
        return key.count < other.key.count
    }
    
    // MARK: - Private
}
