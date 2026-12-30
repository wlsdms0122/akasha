//
//  SQLiteStorageTests.swift
//  AkashaTests
//

import Foundation
import SQLiteKit
import Testing
@testable import Akasha

@Suite("SQLite Storage Tests")
struct SQLiteStorageTests {
    /// A later step, which adds a column to `records`.
    private struct AddedColumn: Migration {
        // MARK: - Property
        let version: Version
        
        // MARK: - Initializer
        // MARK: - Public
        func migrate(_ database: Database) throws(DatabaseError) {
            try database.execute("ALTER TABLE records ADD COLUMN added TEXT")
        }
        
        // MARK: - Private
    }
    
    // MARK: - Property
    private let folder: TemporaryFolder
    private let path: String
    
    // MARK: - Initializer
    init() throws {
        folder = try TemporaryFolder()
        path = folder.url.appending(path: "world.db").path(percentEncoded: false)
    }
    
    // MARK: - Test
    @Test("a store is made with the tables of every step, in the transaction of its body")
    func createsTables() throws {
        // Given
        let step = AddedColumn(version: Version(major: 0, minor: 2, patch: 0))
        let sut = SQLiteStorage(path: path, migrator: Migrator([step, Migration1()]))
        
        // When
        let columns = try sut.create { try $0.run(FetchColumnsOperation(table: "records")) }
        
        // Then
        #expect(columns == ["id", "record", "added"])
        #expect(try sut.read { try $0.run(FetchColumnsOperation(table: "log")) }?.count == 6)
    }
    
    @Test("a write brings an earlier store through the steps after its version before its body runs")
    func migratesEarlierStore() throws {
        // Given
        try createStore(version: Version(major: 0, minor: 1, patch: 0))
        let step = AddedColumn(version: Version(major: 0, minor: 1, patch: 1))
        let sut = SQLiteStorage(path: path, migrator: Migrator([Migration1(), step]))
        
        // When
        let columns = try sut.write { try $0.run(FetchColumnsOperation(table: "records")) }
        
        // Then
        #expect(columns == ["id", "record", "added"])
        #expect(try records() == [[Value("a"), Value("{}"), .null]])
    }
    
    @Test("a write whose body throws leaves the tables of an earlier store as they were")
    func keepsEarlierStore() throws {
        // Given
        try createStore(version: Version(major: 0, minor: 1, patch: 0))
        let step = AddedColumn(version: Version(major: 0, minor: 1, patch: 1))
        let sut = SQLiteStorage(path: path, migrator: Migrator([Migration1(), step]))
        
        // When
        let error = #expect(throws: CancellationError.self) { try sut.write { _ in throw CancellationError() } }
        
        // Then
        #expect(error != nil)
        #expect(try records() == [[Value("a"), Value("{}")]])
    }
    
    @Test("a store takes no step of its own version or an earlier one", arguments: [
        Version(major: 0, minor: 1, patch: 1),
        Version(major: 1, minor: 0, patch: 0)
    ])
    func takesNoStepTwice(version: Version) throws {
        // Given
        try createStore(version: version)
        let step = AddedColumn(version: Version(major: 0, minor: 1, patch: 1))
        let sut = SQLiteStorage(path: path, migrator: Migrator([Migration1(), step]))
        
        // When
        try sut.write { _ in }
        
        // Then
        #expect(try records() == [[Value("a"), Value("{}")]])
    }
    
    @Test("a store without a version in one row takes no step", arguments: [
        "DROP TABLE akasha",
        "DELETE FROM akasha",
        "UPDATE akasha SET version = 'x'",
        "INSERT INTO akasha VALUES ('0.1.0')",
        "ALTER TABLE akasha RENAME COLUMN version TO other"
    ])
    func skipsMalformedVersion(statement: String) throws {
        // Given
        try createStore(version: Version(major: 0, minor: 1, patch: 0))
        try Connection(path: path).write { try $0.execute(statement) }
        let step = AddedColumn(version: Version(major: 0, minor: 1, patch: 1))
        let sut = SQLiteStorage(path: path, migrator: Migrator([Migration1(), step]))
        
        // When
        try sut.write { _ in }
        
        // Then
        #expect(try records() == [[Value("a"), Value("{}")]])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func createStore(version: Version) throws {
        try SQLiteStorage(path: path).create { transaction in
            try transaction.run(InsertVersionOperation(version: version))
            try transaction.run(InsertRecordOperation(id: "a", record: "{}"))
        }
    }
    
    private func records() throws -> [[Value]] {
        try Connection(path: path).read { try $0.fetch("SELECT * FROM records").map(\.values) }
    }
}
