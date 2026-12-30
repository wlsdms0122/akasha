//
//  UpdateVersionOperation.swift
//  Akasha
//

import SQLiteKit

/// Writes the version over the one the store has.
struct UpdateVersionOperation: StoreOperation {
    // MARK: - Property
    let version: Version
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) {
        try database.execute("UPDATE akasha SET version = ?1", [Value(version.text)])
    }
    
    // MARK: - Private
}
