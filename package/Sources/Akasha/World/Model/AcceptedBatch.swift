//
//  AcceptedBatch.swift
//  Akasha
//

struct AcceptedBatch {
    // MARK: - Property
    let rationale: String
    let operations: [JSONValue]
    /// The records the impact lists as added and replaced, as the copy holds them, and the ids it lists as deleted.
    let added: [Record]
    let replaced: [Record]
    let deleted: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
