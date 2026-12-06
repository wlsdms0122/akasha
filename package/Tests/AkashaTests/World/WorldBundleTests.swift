//
//  WorldBundleTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("World Bundle Tests")
struct WorldBundleTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let sut: WorldBundle
    
    /// Each case breaks one form of a world: the statements that break it and the reasons it refuses with.
    private static let tableFaults: [([String], [ShapeReason])] = [
        (["DROP TABLE log"], [reason("log", "", .missing)]),
        (
            ["DROP TABLE records", "CREATE TABLE records (id TEXT, body TEXT)"],
            [reason("records", "/body", .extra), reason("records", "/record", .missing)]
        ),
        (["ALTER TABLE records ADD COLUMN \"a/b~c\""], [reason("records", "/a~1b~0c", .extra)]),
        (["DROP TABLE akasha", "CREATE VIEW akasha AS SELECT '0.1' AS version"], [reason("akasha", "", .missing)]),
        (["DELETE FROM akasha"], [reason("akasha", "", .form)]),
        (["INSERT INTO akasha VALUES ('0.1.0')"], [reason("akasha", "", .form)]),
        (["INSERT INTO akasha VALUES ('x')"], [reason("akasha", "", .form), reason("akasha", "/version", .form)]),
        (["UPDATE akasha SET version = '1.0'"], [reason("akasha", "/version", .form)]),
        (["UPDATE akasha SET version = X'302E31'"], [reason("akasha", "/version", .form)])
    ]
    private static let rowFaults: [([String], [ShapeReason])] = [
        (["INSERT INTO records VALUES ('a', 'not json')"], [reason("records/a", "/record", .form)]),
        (["INSERT INTO records VALUES ('a', '{\"id\": \"b\"}')"], [reason("records/a", "/record", .form)]),
        (["INSERT INTO records VALUES ('a', '{\"name\": \"a\"}')"], [reason("records/a", "/record", .form)]),
        (["INSERT INTO records VALUES ('a', '[\"a\"]')"], [reason("records/a", "/record", .form)]),
        (
            ["INSERT INTO records VALUES ('a', '{\"id\": \"a\", \"id\": \"a\"}')"],
            [reason("records/a", "/record", .form)]
        ),
        (["INSERT INTO records VALUES ('a', X'7B7D')"], [reason("records/a", "/record", .form)]),
        (["INSERT INTO records VALUES (X'61', '{\"id\": \"a\"}')"], [reason("records", "/id", .form)]),
        (["INSERT INTO records VALUES (CAST(X'FF' AS TEXT), '{\"id\": \"a\"}')"], [reason("records", "/id", .form)]),
        (
            [
                "DROP TABLE records",
                "CREATE TABLE records (id TEXT, record TEXT)",
                "INSERT INTO records VALUES ('a', '{\"id\": \"a\"}')",
                "INSERT INTO records VALUES ('a', '{\"id\": \"a\"}')"
            ],
            [reason("records/a", "/id", .form)]
        ),
        (["INSERT INTO log VALUES (2, '', '[]', '[]', '[]', '[]')"], [reason("log", "/batch", .form)]),
        (["INSERT INTO log VALUES (1, '', '{}', '[]', '[]', '[]')"], [reason("log/1", "/ops", .form)]),
        (["INSERT INTO log VALUES (1, X'00', '[]', '[]', '[]', '[]')"], [reason("log/1", "/rationale", .form)]),
        (["INSERT INTO log VALUES (1, '', '[]', '[\"b\", \"a\"]', '[]', '[]')"], [reason("log/1", "/added", .form)]),
        (["INSERT INTO log VALUES (1, '', '[]', '[]', '[1]', '[]')"], [reason("log/1", "/replaced", .form)]),
        (["INSERT INTO log VALUES (1, '', '[]', '[]', '[]', '[\"a\", \"a\"]')"], [reason("log/1", "/deleted", .form)]),
        (
            [
                "DROP TABLE log",
                "CREATE TABLE log (batch, rationale, ops, added, replaced, deleted)",
                "INSERT INTO log VALUES ('x', '', '[]', '[]', '[]', '[]')"
            ],
            [reason("log", "/batch", .form)]
        )
    ]
    
    // MARK: - Initializer
    init() throws {
        folder = try TemporaryFolder()
        sut = WorldBundle(url: folder.url.appending(path: "sollae.akasha"))
    }
    
    // MARK: - Test
    @Test("create makes an empty world of the implementation's version, its tables declared as AKASHA-7 gives")
    func createsEmptyWorld() throws {
        // Given
        let declarations = [
            "CREATE TABLE akasha (version TEXT NOT NULL)",
            "CREATE TABLE log (batch INTEGER NOT NULL PRIMARY KEY, rationale TEXT NOT NULL, ops TEXT NOT NULL, "
                + "added TEXT NOT NULL, replaced TEXT NOT NULL, deleted TEXT NOT NULL)",
            "CREATE TABLE records (id TEXT NOT NULL PRIMARY KEY, record TEXT NOT NULL)"
        ]
        
        // When
        try sut.create()
        
        // Then
        #expect(try sut.read() == World(version: .implementation, records: [], log: []))
        let tables = try database().execute("SELECT sql FROM sqlite_master WHERE type = 'table' ORDER BY name")
        #expect(tables == declarations.map { [DatabaseValue($0)] })
        #expect(try database().execute("PRAGMA encoding") == [[DatabaseValue("UTF-8")]])
    }
    
    @Test("create refuses a bundle that already exists, and leaves it as it was")
    func refusesExistingBundle() throws {
        // Given
        try FileManager.default.createDirectory(at: sut.url, withIntermediateDirectories: false)
        
        // When
        let error = #expect(throws: WorldError.self) { try sut.create() }
        
        // Then
        #expect(error == .exists)
        #expect(try FileManager.default.contentsOfDirectory(atPath: sut.url.path(percentEncoded: false)).isEmpty)
    }
    
    @Test("a bundle that is missing or is a file is not a folder to read")
    func refusesNonFolder() throws {
        // Given
        let file = WorldBundle(url: folder.url.appending(path: "file.akasha"))
        try Data().write(to: file.url)
        
        // When
        let missing = #expect(throws: WorldError.self) { try sut.read() }
        let notFolder = #expect(throws: WorldError.self) { try file.read() }
        
        // Then
        #expect(missing == .notFolder)
        #expect(notFolder == .notFolder)
    }
    
    @Test("a bundle without a file world.db, or whose world.db is not SQLite, refuses with form", arguments: [
        "none",
        "folder",
        "text"
    ])
    func refusesBundleWithoutDatabase(kind: String) throws {
        // Given
        try FileManager.default.createDirectory(at: sut.url, withIntermediateDirectories: false)
        let path = sut.url.appending(path: "world.db")
        if kind == "folder" {
            try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
        }
        if kind == "text" {
            try Data(String(repeating: "not a database, ", count: 64).utf8).write(to: path)
        }
        
        // When
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { try sut.read() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [ShapeReason(file: "", field: "", problem: .form)]))
    }
    
    @Test("a world later than the implementation refuses with version alone, and is read no further")
    func refusesLaterVersion() throws {
        // Given
        try sut.create()
        try database().execute("UPDATE akasha SET version = '0.10.0'")
        try database().execute("DROP TABLE log")
        
        // When
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { try sut.read() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [ShapeReason(file: "akasha", field: "/version", problem: .version)]))
    }
    
    @Test("a table or the row of akasha not of the forms of a world refuses with a reason for each fault",
        arguments: tableFaults)
    func refusesTableFaults(statements: [String], reasons: [ShapeReason]) throws {
        // Given
        try sut.create()
        for statement in statements {
            try database().execute(statement)
        }
        
        // When
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { try sut.read() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: reasons))
    }
    
    @Test("a row of records or log not of the forms of a world refuses with a reason for each fault",
        arguments: rowFaults)
    func refusesRowFaults(statements: [String], reasons: [ShapeReason]) throws {
        // Given
        try sut.create()
        for statement in statements {
            try database().execute(statement)
        }
        
        // When
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { try sut.read() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: reasons))
    }
    
    @Test("a world reads its records by id and its log by batch, whatever else the database and bundle hold")
    func readsWorld() throws {
        // Given
        try sut.create()
        let statements = [
            "INSERT INTO records VALUES ('b', '{\"id\": \"b\", \"n\": 1.0}')",
            "INSERT INTO records VALUES ('Not-Grammar', '{\"id\": \"Not-Grammar\"}')",
            "INSERT INTO records VALUES ('a', '{\"id\": \"a\"}')",
            "INSERT INTO log VALUES (2, 'second', '[{\"delete\": \"c\"}]', '[]', '[]', '[\"c\"]')",
            "INSERT INTO log VALUES (1, 'first', '[]', '[\"a\", \"c\"]', '[]', '[]')",
            "CREATE TABLE cache (key TEXT)"
        ]
        for statement in statements {
            try database().execute(statement)
        }
        try Data("kept".utf8).write(to: sut.url.appending(path: "notes.txt"))
        
        // When
        let world = try sut.read()
        
        // Then
        #expect(world.records.map(\.id) == ["Not-Grammar", "a", "b"])
        #expect(world.records[2].object["n"] == .number(JSONNumber(1)))
        #expect(world.log == [
            LogEntry(batch: 1, rationale: "first", operations: [], added: ["a", "c"], replaced: [], deleted: []),
            LogEntry(
                batch: 2,
                rationale: "second",
                operations: [try JSONParser().parse(#"{"delete": "c"}"#)],
                added: [],
                replaced: [],
                deleted: ["c"]
            )
        ])
    }
    
    @Test("a table and a column are the world's by SQLite's name, whatever the case of their letters")
    func readsNamesInAnyCase() throws {
        // Given
        try sut.create()
        try database().execute("DROP TABLE akasha")
        try database().execute("CREATE TABLE Akasha (VERSION TEXT)")
        try database().execute("INSERT INTO Akasha VALUES ('0.1.0')")
        
        // When
        let world = try sut.read()
        
        // Then
        #expect(world.version == .implementation)
    }
    
    @Test("lock takes the write lock and reads the world under it, refusing a world that is not one")
    func readsUnderLock() throws {
        // Given
        try sut.create()
        try database().execute("UPDATE akasha SET version = '1.0.0'")
        
        // When
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { _ = try sut.lock() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [ShapeReason(file: "akasha", field: "/version", problem: .version)]))
        try database().execute("UPDATE akasha SET version = '0.1.0'")
        let lock = try sut.lock()
        #expect(lock.world == World(version: .implementation, records: [], log: []))
        try lock.release()
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func reason(_ file: String, _ field: String, _ problem: ShapeProblem) -> ShapeReason {
        ShapeReason(file: file, field: field, problem: problem)
    }
    
    private func database() throws -> Database {
        try Database(path: sut.url.appending(path: "world.db").path(percentEncoded: false), creating: false)
    }
}
