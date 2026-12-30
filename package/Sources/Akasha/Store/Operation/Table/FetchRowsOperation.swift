//
//  FetchRowsOperation.swift
//  Akasha
//

import SQLiteKit

/// Every row of a table, with a value for each of `columns`, all of which the table has.
struct FetchRowsOperation: StoreOperation {
    // MARK: - Property
    let table: String
    let columns: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    func execute(_ database: Database) throws(DatabaseError) -> [Row] {
        // A name in quotes is any name but one with a quote in it, which none of the store's columns has.
        let selection = columns.isEmpty ? "1" : columns.map { "\"\($0)\" AS \"\($0)\"" }.joined(separator: ", ")
        
        return try database.fetch("SELECT \(selection) FROM \"\(table)\"")
    }
    
    // MARK: - Private
}
