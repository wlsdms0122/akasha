//
//  DeleteRecordOperation.swift
//  Akasha
//

import SQLiteKit

/// Takes away the row of `records` that has the id.
struct DeleteRecordOperation: StoreOperation {
    // MARK: - Property
    let id: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) {
        try database.execute("DELETE FROM records WHERE id = ?1", [Value(id)])
    }
    
    // MARK: - Private
}
