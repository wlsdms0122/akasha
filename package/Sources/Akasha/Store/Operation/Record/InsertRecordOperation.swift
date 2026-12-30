//
//  InsertRecordOperation.swift
//  Akasha
//

import SQLiteKit

/// Adds a row of `records`.
struct InsertRecordOperation: StoreOperation {
    // MARK: - Property
    let id: String
    let record: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) {
        try database.execute("INSERT INTO records (id, record) VALUES (?1, ?2)", [Value(id), Value(record)])
    }
    
    // MARK: - Private
}
