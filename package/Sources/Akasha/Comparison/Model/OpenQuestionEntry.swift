//
//  OpenQuestionEntry.swift
//  Akasha
//

/// An open question (AKASHA-6, Open questions): its kind, its key as the strings compared in turn, the elements of an
/// array each one of them, and the entry as AKASHA-6 writes it.
struct OpenQuestionEntry: Equatable {
    // MARK: - Property
    let kind: OpenQuestionKind
    let key: [String]
    let json: JSONValue
    
    // MARK: - Initializer
    init(kind: OpenQuestionKind, key: [String], json: JSONValue) {
        self.kind = kind
        self.key = key
        self.json = json
    }
    
    // MARK: - Public
    /// Whether it has the kind and key of `other`, which makes the two one question (AKASHA-1, Acceptance).
    func isSame(as other: OpenQuestionEntry) -> Bool {
        kind == other.kind && key == other.key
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
