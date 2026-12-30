//
//  UpdateRecordOperation.swift
//  Akasha
//

import SQLiteKit

/// Writes the text of the row of `records` that has the id.
struct UpdateRecordOperation: StoreOperation {
    // MARK: - Property
    let id: String
    let record: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) {
        try database.execute("UPDATE records SET record = ?2 WHERE id = ?1", [Value(id), Value(record)])
    }
    
    // MARK: - Private
}
