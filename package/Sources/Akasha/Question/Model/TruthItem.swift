//
//  TruthItem.swift
//  Akasha
//

/// An item of a `truth` question: its label, its proposition, and the JSON it is written as.
struct TruthItem {
    // MARK: - Property
    let label: String
    let proposition: Proposition
    let written: JSONValue
    /// The ids the proposition names, each to be looked up in the canon.
    let references: [Reference]
    
    // MARK: - Initializer
    init(label: String, proposition: Proposition, written: JSONValue, references: [Reference]) {
        self.label = label
        self.proposition = proposition
        self.written = written
        self.references = references
    }
    
    // MARK: - Public
    // MARK: - Private
}
