//
//  StoreOperation.swift
//  Akasha
//

import SQLiteKit

/// One statement over the store's tables, or a few that belong together. It speaks of tables, columns and their
/// values, and opens no transaction of its own.
protocol StoreOperation {
    associatedtype Result
    
    func execute(_ database: Database) throws(DatabaseError) -> Result
}
