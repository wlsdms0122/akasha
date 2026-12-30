//
//  FetchColumnsOperation.swift
//  Akasha
//

import SQLiteKit

/// The names of a table's columns as declared, or `nil` where the database has no table of the name.
struct FetchColumnsOperation: StoreOperation {
    // MARK: - Property
    let table: String
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) -> [String]? {
        let found = try database.fetch(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?1 COLLATE NOCASE",
            [Value(table)]
        )
        guard !found.isEmpty else { return nil }
        
        return try database.fetch("SELECT name FROM pragma_table_xinfo(?1)", [Value(table)])
            .compactMap { $0["name"]?.string }
    }
    
    // MARK: - Private
}
