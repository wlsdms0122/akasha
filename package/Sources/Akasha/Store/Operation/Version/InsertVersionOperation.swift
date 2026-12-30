//
//  InsertVersionOperation.swift
//  Akasha
//

import SQLiteKit

/// Writes the version of a new store.
struct InsertVersionOperation: StoreOperation {
    // MARK: - Property
    let version: Version
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) {
        try database.execute("INSERT INTO akasha (version) VALUES (?1)", [Value(version.text)])
    }
    
    // MARK: - Private
}
