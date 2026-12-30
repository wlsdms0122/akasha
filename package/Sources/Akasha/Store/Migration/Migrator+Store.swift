//
//  Migrator+Store.swift
//  Akasha
//

extension Migrator {
    /// The history of the store's tables.
    static let store = Migrator([
        Migration1()
    ])
}
