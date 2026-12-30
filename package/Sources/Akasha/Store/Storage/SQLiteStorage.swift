//
//  SQLiteStorage.swift
//  Akasha
//

import SQLiteKit

/// How the store's database is opened, brought to the last form of its tables and given transactions.
struct SQLiteStorage {
    // MARK: - Property
    private let path: String
    private let migrator: Migrator
    
    // MARK: - Initializer
    init(path: String, migrator: Migrator = .store) {
        self.path = path
        self.migrator = migrator
    }
    
    // MARK: - Public
    /// Makes the file and its tables, and runs the body in the transaction that makes them.
    func create<Result>(_ body: (StoreTransaction) throws -> Result) throws -> Result {
        try Connection(path: path, creating: true).write { database in
            try migrator.migrate(database, from: nil)
            
            return try body(StoreTransaction(database))
        }
    }
    
    /// Runs the body in a transaction that can only read.
    func read<Result>(_ body: (StoreTransaction) throws -> Result) throws -> Result {
        try Connection(path: path).read { database in try body(StoreTransaction(database)) }
    }
    
    /// Runs the body under the write lock. The tables are brought to their last form in the same transaction, so a
    /// body that throws leaves them as they were too.
    func write<Result>(_ body: (StoreTransaction) throws -> Result) throws -> Result {
        try Connection(path: path).write { database in
            let transaction = StoreTransaction(database)
            if let version = try transaction.run(FetchVersionOperation()) {
                try migrator.migrate(database, from: version)
            }
            
            return try body(transaction)
        }
    }
    
    // MARK: - Private
}
