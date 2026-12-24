//
//  WorldCopyTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("World Copy Tests")
struct WorldCopyTests {
    // MARK: - Property
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reason about a record points to its last put, or to its row of the world where the batch did not put it")
    func locatesReasons() throws {
        // Given
        var sut = WorldCopy(records: [try record(#"{"id": "a"}"#), try record(#"{"id": "b"}"#)])
        
        // When
        sut.put(try record(#"{"id": "c"}"#), at: 0)
        sut.put(try record(#"{"id": "b", "n": 1}"#), at: 1)
        sut.put(try record(#"{"id": "c", "n": 2}"#), at: 2)
        _ = sut.delete("b")
        sut.put(try record(#"{"id": "b"}"#), at: 4)
        
        // Then
        #expect(sut.reason(about: "a", field: "", problem: .form) == ShapeReason(
            id: "a",
            file: "records/a",
            field: "",
            problem: .form
        ))
        #expect(sut.reason(about: "b", field: "/n", problem: .missing) == ShapeReason(
            operation: 4,
            id: "b",
            file: nil,
            field: "/n",
            problem: .missing
        ))
        #expect(sut.reason(about: "c", field: "/id", problem: .form) == ShapeReason(
            operation: 2,
            id: "c",
            file: nil,
            field: "/id",
            problem: .form
        ))
    }
    
    @Test("a record put without a string id is kept apart, and a reason about it points into its put")
    func locatesReasonsOfUnplacedRecord() throws {
        // Given
        var sut = WorldCopy(records: [])
        let field = JSONPointer().appending("kind")
        
        // When
        sut.put(unplaced: JSONObject(distinct: []), at: 3)
        
        // Then
        #expect(sut.records.isEmpty)
        #expect(sut.unplaced.map(\.operation) == [3])
        #expect(sut.reason(at: .operation(3), field: field, problem: .missing) == ShapeReason(
            operation: 3,
            file: nil,
            field: "/record/kind",
            problem: .missing
        ))
    }
    
    @Test("a delete removes a record the copy holds at that point and no other")
    func deletesHeldRecords() throws {
        // Given
        var sut = WorldCopy(records: [try record(#"{"id": "a"}"#)])
        
        // When
        let deleted = [sut.delete("a"), sut.delete("a"), sut.delete("b")]
        
        // Then
        #expect(deleted == [true, false, false])
        #expect(sut.records.isEmpty)
    }
    
    @Test("the changes are every id on one side only or whose records differ, by code point, equal puts left out")
    func listsChanges() throws {
        // Given
        let world = [
            try record(#"{"id": "b", "n": 1}"#),
            try record(#"{"id": "d", "n": 1.0}"#),
            try record(#"{"id": "e"}"#)
        ]
        var sut = WorldCopy(records: world)
        
        // When
        sut.put(try record(#"{"id": "c"}"#), at: 0)
        sut.put(try record(#"{"id": "b", "n": 2}"#), at: 1)
        sut.put(try record(#"{"id": "d", "n": 10e-1}"#), at: 2)
        _ = sut.delete("e")
        sut.put(try record(#"{"id": "a"}"#), at: 4)
        _ = sut.delete("a")
        sut.put(try record(#"{"id": "é"}"#), at: 6)
        
        // Then
        #expect(sut.changes == [
            .replaced("b", fields: [.changed("/n")]),
            .added("c"),
            .deleted("e"),
            .added("\u{E9}")
        ])
        #expect(sut.records.map(\.id) == ["b", "c", "d", "\u{E9}"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func record(_ text: String) throws -> Record {
        guard case let .object(object) = try parser.parse(text) else { throw JSONParseError.syntax(offset: 0) }
        
        return try #require(Record(object))
    }
}
