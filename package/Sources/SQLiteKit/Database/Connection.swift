//
//  Connection.swift
//  SQLiteKit
//

import SQLite3

/// One open database file. Everything done to it runs inside a transaction, which commits whole, or rolls back whole
/// where its body throws.
public final class Connection {
    // MARK: - Property
    private let database: Database
    
    // MARK: - Initializer
    /// A commit is written out to the storage device before it returns: `FULL` syncs at each commit, and on macOS
    /// only `fullfsync` makes the device write out its cache.
    public init(path: String, creating: Bool = false) throws(DatabaseError) {
        database = try Database(path: path, creating: creating)
        
        try database.execute("PRAGMA synchronous = FULL")
        try database.execute("PRAGMA fullfsync = ON")
        if creating {
            try database.execute("PRAGMA encoding = 'UTF-8'")
        }
    }
    
    // MARK: - Public
    /// The body sees one state of the file, and SQLite refuses a write from inside it.
    public func read<Result>(_ body: (Database) throws -> Result) throws -> Result {
        try database.execute("PRAGMA query_only = ON")
        
        defer { _ = try? database.execute("PRAGMA query_only = OFF") }
        
        return try transaction("BEGIN", body)
    }
    
    /// Takes the write lock before the body runs, and throws `busy` at once where another connection holds it. Every
    /// other lock is waited for.
    public func write<Result>(_ body: (Database) throws -> Result) throws -> Result {
        database.waitsWhenBusy = false
        
        defer { database.waitsWhenBusy = true }
        
        return try transaction("BEGIN IMMEDIATE") { database in
            database.waitsWhenBusy = true
            
            return try body(database)
        }
    }
    
    // MARK: - Private
    private func transaction<Result>(_ begin: String, _ body: (Database) throws -> Result) throws -> Result {
        try database.execute(begin)
        
        do {
            let result = try body(database)
            try database.execute("COMMIT")
            
            return result
        } catch {
            // Some failures have rolled the transaction back already.
            if database.isInsideTransaction {
                _ = try? database.execute("ROLLBACK")
            }
            
            throw error
        }
    }
}
