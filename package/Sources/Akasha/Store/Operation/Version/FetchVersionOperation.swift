//
//  FetchVersionOperation.swift
//  Akasha
//

import SQLiteKit

/// The version the store was last written with, or `nil` where its table does not hold one in one row.
struct FetchVersionOperation: StoreOperation {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) -> Version? {
        guard try FetchColumnsOperation(table: "akasha").execute(database) != nil else { return nil }
        
        let columns = try database.fetch(
            "SELECT name FROM pragma_table_xinfo('akasha') WHERE name = 'version' COLLATE NOCASE"
        )
        guard !columns.isEmpty else { return nil }
        
        let rows = try FetchRowsOperation(table: "akasha", columns: ["version"]).execute(database)
        guard rows.count == 1 else { return nil }
        
        return rows[0]["version"]?.string.flatMap { Version($0) }
    }
    
    // MARK: - Private
}
