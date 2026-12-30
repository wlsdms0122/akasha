//
//  ConnectionTests.swift
//  SQLiteKitTests
//

import Foundation
import Testing
@testable import SQLiteKit

@Suite("Connection Tests")
struct ConnectionTests {
    // MARK: - Property
    private let path: String
    private let sut: Connection
    
    // MARK: - Initializer
    init() throws {
        path = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).path(percentEncoded: false)
        sut = try Connection(path: path, creating: true)
        try sut.write { try $0.execute("CREATE TABLE t (a)") }
    }
    
    // MARK: - Test
    @Test("a write commits whole where its body returns")
    func commits() throws {
        // Given
        defer { removeFile() }
        
        // When
        let result = try sut.write { database in
            try database.execute("INSERT INTO t VALUES (1)")
            return "done"
        }
        
        // Then
        #expect(result == "done")
        #expect(try rows() == [[.integer(1)]])
    }
    
    @Test("a write rolls back whole where its body throws, and the connection goes on")
    func rollsBack() throws {
        // Given
        defer { removeFile() }
        
        // When
        let error = #expect(throws: CancellationError.self) {
            try sut.write { database in
                try database.execute("INSERT INTO t VALUES (1)")
                throw CancellationError()
            }
        }
        
        // Then
        #expect(error != nil)
        #expect(try rows().isEmpty)
        try sut.write { try $0.execute("INSERT INTO t VALUES (2)") }
        #expect(try rows() == [[.integer(2)]])
    }
    
    @Test("a read refuses a write from inside its body, and a write after it is taken")
    func readsAlone() throws {
        // Given
        defer { removeFile() }
        
        // When
        let error = #expect(throws: DatabaseError.self) {
            try sut.read { try $0.execute("INSERT INTO t VALUES (1)") }
        }
        
        // Then
        #expect(error == .failure(code: 8, message: "attempt to write a readonly database"))
        #expect(try rows().isEmpty)
        try sut.write { try $0.execute("INSERT INTO t VALUES (2)") }
        #expect(try rows() == [[.integer(2)]])
    }
    
    @Test("a second write is busy at once while one runs, and a read sees the state before it")
    func refusesSecondWrite() throws {
        // Given
        defer { removeFile() }
        let other = try Connection(path: path)
        
        // When
        let (error, seen) = try sut.write { database in
            try database.execute("INSERT INTO t VALUES (1)")
            let error = #expect(throws: DatabaseError.self) { try other.write { _ in } }
            
            return (error, try other.read { try $0.fetch("SELECT a FROM t").count })
        }
        
        // Then
        #expect(error == .busy(message: "database is locked"))
        #expect(seen == 0)
        #expect(try rows() == [[.integer(1)]])
        try other.write { try $0.execute("INSERT INTO t VALUES (2)") }
    }
    
    @Test("a commit is synced in full, and a new file holds its text as UTF-8")
    func configures() throws {
        // Given
        defer { removeFile() }
        let names = ["synchronous", "fullfsync", "encoding"]
        
        // When
        let values = try names.map { name in try sut.read { try $0.fetch("PRAGMA \(name)")[0].values } }
        
        // Then
        #expect(values == [[.integer(2)], [.integer(1)], [Value("UTF-8")]])
    }
    
    @Test("a file that is missing is not made unless asked, and one that is no database says so")
    func refusesOtherFiles() throws {
        // Given
        removeFile()
        
        // When
        let missing = #expect(throws: DatabaseError.self) { _ = try Connection(path: path) }
        try Data(String(repeating: "not a database, ", count: 64).utf8).write(to: URL(filePath: path))
        defer { removeFile() }
        let text = #expect(throws: DatabaseError.self) { try Connection(path: path).read { _ in } }
        
        // Then
        #expect(missing == .failure(code: 14, message: "unable to open database file"))
        #expect(text == .notDatabase(message: "file is not a database"))
        _ = sut
    }
    
    // MARK: - Public
    // MARK: - Private
    private func rows() throws -> [[Value]] {
        try sut.read { try $0.fetch("SELECT a FROM t").map(\.values) }
    }
    
    private func removeFile() {
        try? FileManager.default.removeItem(atPath: path)
    }
}
