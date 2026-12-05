//
//  Canon.swift
//  Akasha
//

/// The copy's records read into the forms of their types, which the stages after the shape stage read.
struct Canon {
    // MARK: - Property
    /// In ascending code point order of their ids.
    let records: [CanonRecord]
    /// The ids of the world's branches, in ascending code point order; a world without them has one course
    /// (AKASHA-9).
    let branches: [String]
    
    /// Keyed by the UTF-8 of the id, as `WorldCopy` keys its records.
    private let index: [[UInt8]: CanonRecord]
    
    // MARK: - Initializer
    init(records: [CanonRecord], branches: [String]) {
        self.records = records
        self.branches = branches
        self.index = Dictionary(records.map { (Array($0.id.utf8), $0) }) { _, last in last }
    }
    
    // MARK: - Public
    func record(_ id: String) -> CanonRecord? {
        index[Array(id.utf8)]
    }
    
    // MARK: - Private
}
