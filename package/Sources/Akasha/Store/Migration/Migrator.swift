//
//  Migrator.swift
//  Akasha
//

import SQLiteKit

/// Moves a database along a history of migrations. How far it has come is the version its world was last written
/// with, which the store keeps, so the migrator is told it.
struct Migrator: Sendable {
    // MARK: - Property
    /// In ascending order of their versions.
    let migrations: [any Migration]
    
    // MARK: - Initializer
    init(_ migrations: [any Migration]) {
        self.migrations = migrations.sorted { $0.version < $1.version }
    }
    
    // MARK: - Public
    /// Takes, in order, every step later than `version`, or every step where the database is new and has none.
    func migrate(_ database: Database, from version: Version?) throws(DatabaseError) {
        for migration in migrations where version.map({ $0 < migration.version }) ?? true {
            try migration.migrate(database)
        }
    }
    
    // MARK: - Private
}
