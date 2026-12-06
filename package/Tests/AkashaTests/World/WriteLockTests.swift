//
//  WriteLockTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Write Lock Tests")
struct WriteLockTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let bundle: WorldBundle
    private let parser = JSONParser()
    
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
        let sut = try bundle.lock()
        try sut.write(first)
        let other = try bundle.lock()
        try other.write(second)
        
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
        let sut = try bundle.lock()
        try sut.write(batch)
        
        // Then
        let records = try database().execute("SELECT record FROM records")
        let log = try database().execute("SELECT ops, added, replaced, deleted FROM log")
        #expect(records == [[DatabaseValue("{\"b\":[1.5,\"\u{E9}\"],\"id\":\"a\"}")]])
        #expect(log == [[
            DatabaseValue("[{\"put\":{\"b\":[1.5,\"\u{E9}\"],\"id\":\"a\"}}]"),
            DatabaseValue("[\"a\"]"),
            DatabaseValue("[]"),
            DatabaseValue("[]")
        ]])
    }
    
    @Test("a second write lock refuses with locked while the first is held, and reading does not wait for it")
    func refusesSecondLock() throws {
        // Given
        let sut = try bundle.lock()
        
        // When
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { _ = try bundle.lock() }
        let world = try bundle.read()
        try sut.release()
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [ShapeReason(file: "", field: nil, problem: .locked)]))
        #expect(world == World(version: .implementation, records: [], log: []))
        let next = try bundle.lock()
        try next.release()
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
        let earlier = try bundle.lock()
        try earlier.write(first)
        
        // When
        let sut = try bundle.lock()
        let result: Result<Void, DatabaseError>
        do {
            try sut.write(clashing)
            result = .success(())
        } catch {
            result = .failure(error)
        }
        
        // Then
        #expect((try? result.get()) == nil)
        let world = try bundle.read()
        #expect(world.records.map(\.id) == ["a"])
        #expect(world.log.map(\.batch) == [1])
    }
    
    @Test("a batch written to a world of an earlier version writes the implementation's version")
    func raisesEarlierVersion() throws {
        // Given
        try database().execute("UPDATE akasha SET version = '0.0.0'")
        let batch = AcceptedBatch(rationale: "", operations: [], added: [], replaced: [], deleted: [])
        
        // When
        let sut = try bundle.lock()
        let earlier = sut.world.version
        try sut.write(batch)
        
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
    
    private func database() throws -> Database {
        try Database(path: bundle.url.appending(path: "world.db").path(percentEncoded: false), creating: false)
    }
}
