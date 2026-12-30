//
//  MigratorTests.swift
//  AkashaTests
//

import SQLiteKit
import Testing
@testable import Akasha

@Suite("Migrator Tests")
struct MigratorTests {
    /// A step that writes down its version.
    private struct Noted: Migration {
        // MARK: - Property
        let version: Version
        
        // MARK: - Initializer
        // MARK: - Public
        func migrate(_ database: Database) throws(DatabaseError) {
            try database.execute("INSERT INTO taken VALUES (?1)", [Value(version.text)])
        }
        
        // MARK: - Private
    }
    
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("the steps later than a version are taken in order, and every one from none", arguments: [
        (nil, ["0.0.0", "0.2.0", "0.10.0"]),
        (Version(major: 0, minor: 0, patch: 0), ["0.2.0", "0.10.0"]),
        (Version(major: 0, minor: 1, patch: 9), ["0.2.0", "0.10.0"]),
        (Version(major: 0, minor: 2, patch: 0), ["0.10.0"]),
        (Version(major: 0, minor: 10, patch: 0), [])
    ] as [(Version?, [String])])
    func takesLaterSteps(version: Version?, taken: [String]) throws {
        // Given
        let sut = Migrator([(0, 10), (0, 0), (0, 2)].map { major, minor in
            Noted(version: Version(major: major, minor: minor, patch: 0))
        })
        let connection = try Connection(path: ":memory:", creating: true)
        
        // When
        let rows = try connection.write { database in
            try database.execute("CREATE TABLE taken (version)")
            try sut.migrate(database, from: version)
            return try database.fetch("SELECT version FROM taken ORDER BY rowid")
        }
        
        // Then
        #expect(rows.map { $0["version"]?.string } == taken)
    }
    
    @Test("the store's steps start at the least version, each is later than the last, and none is past Akasha's")
    func storeStepsAscend() {
        // Given
        let sut = Migrator.store
        
        // When
        let versions = sut.migrations.map(\.version)
        
        // Then
        #expect(versions.first == Version(major: 0, minor: 0, patch: 0))
        #expect(zip(versions, versions.dropFirst()).allSatisfy { $0 < $1 })
        #expect(versions.allSatisfy { $0 <= .implementation })
    }
    
    // MARK: - Public
    // MARK: - Private
}
