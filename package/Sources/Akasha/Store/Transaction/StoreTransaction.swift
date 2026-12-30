//
//  StoreTransaction.swift
//  Akasha
//

import SQLiteKit

/// An open transaction as the work above the store holds one: operations run in it, SQL does not.
struct StoreTransaction {
    // MARK: - Property
    private let database: Database
    
    // MARK: - Initializer
    init(_ database: Database) {
        self.database = database
    }
    
    // MARK: - Public
    func run<Kind: StoreOperation>(_ operation: Kind) throws(DatabaseError) -> Kind.Result {
        try operation.execute(database)
    }
    
    // MARK: - Private
}
