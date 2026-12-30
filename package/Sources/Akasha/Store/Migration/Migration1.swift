//
//  Migration1.swift
//  Akasha
//

import SQLiteKit

/// The first tables. Its version is the least there is, so every world has taken it.
struct Migration1: Migration {
    // MARK: - Property
    let version = Version(major: 0, minor: 0, patch: 0)
    
    // MARK: - Initializer
    // MARK: - Public
    func migrate(_ database: Database) throws(DatabaseError) {
        try database.execute("CREATE TABLE akasha (version TEXT NOT NULL)")
        try database.execute("CREATE TABLE records (id TEXT NOT NULL PRIMARY KEY, record TEXT NOT NULL)")
        try database.execute(
            """
            CREATE TABLE log (batch INTEGER NOT NULL PRIMARY KEY, rationale TEXT NOT NULL, ops TEXT NOT NULL, \
            added TEXT NOT NULL, replaced TEXT NOT NULL, deleted TEXT NOT NULL)
            """
        )
    }
    
    // MARK: - Private
}
