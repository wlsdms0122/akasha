//
//  Migration.swift
//  Akasha
//

import SQLiteKit

/// One step in the history of the store's tables. A step that has shipped never changes; the next change is a new
/// step.
protocol Migration: Sendable {
    /// The first version whose worlds have the tables the step leaves.
    var version: Version { get }
    
    func migrate(_ database: Database) throws(DatabaseError)
}
