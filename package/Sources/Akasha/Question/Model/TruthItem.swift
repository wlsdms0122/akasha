//
//  TruthItem.swift
//  Akasha
//

/// An item of a `truth` question (AKASHA-6, Items): its label, its proposition, the JSON the proposition is read from,
/// with marks rewritten as their events, and the JSON it is written as.
struct TruthItem {
    // MARK: - Property
    let label: String
    let proposition: Proposition
    let read: JSONValue
    let written: JSONValue
    /// The ids the proposition names, each to be looked up in the canon.
    let references: [Reference]
    
    // MARK: - Initializer
    init(label: String, proposition: Proposition, read: JSONValue, written: JSONValue, references: [Reference]) {
        self.label = label
        self.proposition = proposition
        self.read = read
        self.written = written
        self.references = references
    }
    
    // MARK: - Public
    // MARK: - Private
}
