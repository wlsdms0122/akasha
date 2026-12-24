//
//  CodePointString.swift
//  Akasha
//

/// A string equal to another by its code points, as two JSON strings are. Swift's `String` compares by canonical
/// equivalence, which holds a composed character equal to its decomposed form.
struct CodePointString: Hashable, Sendable {
    // MARK: - Property
    let text: String
    
    // MARK: - Initializer
    init(_ text: String) {
        self.text = text
    }
    
    // MARK: - Lifecycle
    static func == (lhs: CodePointString, rhs: CodePointString) -> Bool {
        // Two strings have the same code points where they have the same UTF-8 bytes.
        lhs.text.utf8.elementsEqual(rhs.text.utf8)
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(text.utf8.count)
        for byte in text.utf8 {
            hasher.combine(byte)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
