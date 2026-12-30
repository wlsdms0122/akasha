//
//  DatabaseTests.swift
//  SQLiteKitTests
//

import Testing
@testable import SQLiteKit

@Suite("Database Tests")
struct DatabaseTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a value comes back as it was bound, of its storage class and byte for byte", arguments: [
        Value.null,
        .integer(.min),
        .real(0.1),
        Value(""),
        Value("\u{AC00}\u{0}a"),
        .text([0xFF, 0x61]),
        .blob([]),
        .blob([0, 0xFF])
    ])
    func keepsValue(value: Value) throws {
        // Given
        let sut = try Database(path: ":memory:", creating: true)
        
        // When
        let rows = try sut.fetch("SELECT ?1 AS a, ?1", [value])
        
        // Then
        #expect(rows.map(\.values) == [[value, value]])
        #expect(rows[0]["a"] == value)
        #expect(rows[0]["b"] == nil)
    }
    
    @Test("a statement SQLite refuses throws what SQLite says of it")
    func refusesStatement() throws {
        // Given
        let sut = try Database(path: ":memory:", creating: true)
        
        // When
        let error = #expect(throws: DatabaseError.self) { try sut.execute("SELECT a FROM t") }
        
        // Then
        #expect(error == .failure(code: 1, message: "no such table: t"))
        #expect(error?.message == "no such table: t")
    }
    
    @Test("text that is not UTF-8 has no string")
    func readsString() throws {
        // Given
        let sut: [Value] = [Value("\u{E9}"), .text([0xFF]), .blob([0x61]), .integer(1), .null]
        
        // When
        let strings = sut.map(\.string)
        
        // Then
        #expect(strings == ["\u{E9}", nil, nil, nil, nil])
    }
    
    // MARK: - Public
    // MARK: - Private
}
