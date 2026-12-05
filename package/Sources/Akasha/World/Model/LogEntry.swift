//
//  LogEntry.swift
//  Akasha
//

struct LogEntry: Equatable {
    // MARK: - Property
    let batch: Int
    let rationale: String
    let operations: [JSONValue]
    /// Ids in ascending code point order.
    let added: [String]
    let replaced: [String]
    let deleted: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
