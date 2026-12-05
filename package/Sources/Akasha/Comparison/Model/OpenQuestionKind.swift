//
//  OpenQuestionKind.swift
//  Akasha
//

/// The kind of an open question (AKASHA-6, Open questions), in the order of its table.
enum OpenQuestionKind: String, CaseIterable {
    // MARK: - Property
    case undecided
    case time
    case source
    case way
    case claim
    
    /// Its place in the order of the table.
    var rank: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
