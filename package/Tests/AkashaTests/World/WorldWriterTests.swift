//
//  WorldWriterTests.swift
//  AkashaTests
//

import Foundation
import SQLiteKit
import Testing
@testable import Akasha

@Suite("World Writer Tests")
struct WorldWriterTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let bundle: WorldBundle
    private let parser = JSONParser()
    
    private var path: String {
        bundle.url.appending(path: "world.db").path(percentEncoded: false)
    }
    
    // MARK: - Initializer
    init() throws {
        folder = try TemporaryFolder()
        bundle = WorldBundle(url: folder.url.appending(path: "sollae.akasha"))
        try bundle.create()
    }
    
    // MARK: - Test
    @Test("a batch adds, replaces and deletes its records and logs itself as the next batch")
    func writesBatch() throws {
        // Given
        let first = AcceptedBatch(
            rationale: "the twins",
            operations: [try parser.parse(#"{"put": {"id": "b"}}"#), try parser.parse(#"{"put": {"id": "a"}}"#)],
            added: [try record(#"{"id": "b", "n": 1}"#), try record(#"{"id": "a"}"#)],
            replaced: [],
            deleted: []
        )
        let second = AcceptedBatch(
            rationale: "",
            operations: [try parser.parse(#"{"delete": "b"}"#), try parser.parse(#"{"put": {"id": "a", "n": 2}}"#)],
            added: [],
            replaced: [try record(#"{"id": "a", "n": 2}"#)],
            deleted: ["b"]
        )
        
        // When
        try write { sut, world in
            try sut.write(first, over: world)
            try sut.write(second, over: world)
        }
        
        // Then
        let world = try bundle.read()
        #expect(world.records == [try record(#"{"id": "a", "n": 2}"#)])
        #expect(world.log == [
            LogEntry(
                batch: 1,
                rationale: "the twins",
                operations: first.operations,
                added: ["a", "b"],
                replaced: [],
                deleted: []
            ),
            LogEntry(batch: 2, rationale: "", operations: second.operations, added: [], replaced: ["a"], deleted: ["b"])
        ])
    }
    
    @Test("a record, the ops and the ids are written in the compact form")
    func writesCompactForm() throws {
        // Given
        let batch = AcceptedBatch(
            rationale: "r",
            operations: [try parser.parse(#"{ "put" : { "id" : "a" , "b" : [ 1.50 , "é" ] } }"#)],
            added: [try record(#"{ "id" : "a" , "b" : [ 1.50 , "é" ] }"#)],
            replaced: [],
            deleted: []
        )
        
        // When
        try write { sut, world in try sut.write(batch, over: world) }
        
        // Then
        let records = try fetch("SELECT record FROM records")
        let log = try fetch("SELECT ops, added, replaced, deleted FROM log")
        #expect(records == [[Value("{\"b\":[1.5,\"\u{E9}\"],\"id\":\"a\"}")]])
        #expect(log == [[
            Value("[{\"put\":{\"b\":[1.5,\"\u{E9}\"],\"id\":\"a\"}}]"),
            Value("[\"a\"]"),
            Value("[]"),
            Value("[]")
        ]])
    }
    
    @Test("a batch that fails to be written leaves nothing of it")
    func failedWriteLeavesNothing() throws {
        // Given
        let first = AcceptedBatch(
            rationale: "",
            operations: [],
            added: [try record(#"{"id": "a"}"#)],
            replaced: [],
            deleted: []
        )
        let clashing = AcceptedBatch(
            rationale: "",
            operations: [],
            added: [try record(#"{"id": "c"}"#), try record(#"{"id": "a"}"#)],
            replaced: [],
            deleted: []
        )
        try write { sut, world in try sut.write(first, over: world) }
        
        // When
        let error = #expect(throws: DatabaseError.self) {
            try write { sut, world in try sut.write(clashing, over: world) }
        }
        
        // Then
        #expect(error?.message == "UNIQUE constraint failed: records.id")
        let world = try bundle.read()
        #expect(world.records.map(\.id) == ["a"])
        #expect(world.log.map(\.batch) == [1])
    }
    
    @Test("a batch written to a world of an earlier version writes the implementation's version")
    func raisesEarlierVersion() throws {
        // Given
        try Connection(path: path).write { try $0.execute("UPDATE akasha SET version = '0.0.0'") }
        let batch = AcceptedBatch(rationale: "", operations: [], added: [], replaced: [], deleted: [])
        
        // When
        let earlier = try write { sut, world in
            try sut.write(batch, over: world)
            return world.version
        }
        
        // Then
        #expect(earlier == Version(major: 0, minor: 0, patch: 0))
        #expect(try bundle.read().version == .implementation)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func record(_ text: String) throws -> Record {
        guard case let .object(object) = try parser.parse(text) else { throw JSONParseError.syntax(offset: 0) }
        
        return try #require(Record(object))
    }
    
    private func write<Result>(_ body: (WorldWriter, World) throws -> Result) throws -> Result {
        try SQLiteStorage(path: path).write { transaction in
            try body(WorldWriter(transaction: transaction), try WorldReader(transaction: transaction).read())
        }
    }
    
    private func fetch(_ statement: String) throws -> [[Value]] {
        try Connection(path: path).read { try $0.fetch(statement).map(\.values) }
    }
}
