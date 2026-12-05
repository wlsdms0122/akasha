//
//  World.swift
//  Akasha
//

struct World: Equatable {
    // MARK: - Property
    let version: Version
    /// In ascending code point order of their ids.
    let records: [Record]
    /// In the order accepted.
    let log: [LogEntry]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
