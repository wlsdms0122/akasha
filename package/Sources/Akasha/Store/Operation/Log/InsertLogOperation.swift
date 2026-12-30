//
//  InsertLogOperation.swift
//  Akasha
//

import SQLiteKit

/// Adds a row of `log`, its `batch` one more than the greatest there, or 1 where there is none.
struct InsertLogOperation: StoreOperation {
    // MARK: - Property
    let rationale: String
    let operations: String
    let added: String
    let replaced: String
    let deleted: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) {
        try database.execute(
            """
            INSERT INTO log (batch, rationale, ops, added, replaced, deleted) \
            VALUES ((SELECT coalesce(max(batch), 0) + 1 FROM log), ?1, ?2, ?3, ?4, ?5)
            """,
            [Value(rationale), Value(operations), Value(added), Value(replaced), Value(deleted)]
        )
    }
    
    // MARK: - Private
}
