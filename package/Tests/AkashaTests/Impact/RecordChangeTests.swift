//
//  RecordChangeTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Record Change Tests")
struct RecordChangeTests {
    // MARK: - Property
    private let parser = JSONParser()
    
    /// Each case is the old and new value of `participants` and the entities its array gains and loses, `nil` where
    /// it is not an array of objects each with an entity in both.
    private static let entityCases: [(String, String, [String]?, [String]?)] = [
        (#"[{"entity": "b"}, {"entity": "a"}]"#, #"[{"entity": "c"}, {"entity": "a"}, {"entity": "c"}]"#, ["c"], ["b"]),
        (#"[]"#, #"[{"entity": "a", "stage": "x"}]"#, ["a"], []),
        (#"[{"entity": "a"}]"#, #"[{"entity": "a", "stage": "x"}]"#, [], []),
        (#"[{"entity": "a"}]"#, #"[{"entity": "a"}, {"stage": "x"}]"#, nil, nil),
        (#"[{"entity": "a"}]"#, #"[{"entity": 1}]"#, nil, nil),
        (#"[{"entity": "a"}]"#, #"{"entity": "a"}"#, nil, nil),
        (#"[{"entity": "a"}]"#, #"["a"]"#, nil, nil)
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a record on one side only is added or deleted, and equal records are no change")
    func comparesPresence() throws {
        // Given
        let old = try record(#"{"id": "a", "n": 1}"#)
        let new = try record(#"{"n": 1.0, "id": "a"}"#)
        
        // When
        let sut = [
            RecordChange(id: "a", old: nil, new: new),
            RecordChange(id: "a", old: old, new: nil),
            RecordChange(id: "a", old: old, new: new),
            RecordChange(id: "a", old: nil, new: nil)
        ]
        
        // Then
        #expect(sut == [.added("a"), .deleted("a"), nil, nil])
    }
    
    @Test("a replaced record lists its top-level fields that differ, by code point, as added, removed or changed")
    func listsFields() throws {
        // Given
        let old = try record(#"{"id": "a", "type": "event", "b": [1], "z": {"x": 1}, "é": 1}"#)
        let new = try record(#"{"id": "a", "type": "event", "b": [1, 2], "c": null, "z": {"x": 1}}"#)
        
        // When
        let sut = RecordChange(id: "a", old: old, new: new)
        
        // Then
        #expect(sut == .replaced("a", fields: [.changed("b", entities: nil), .added("c"), .removed("\u{E9}")]))
        #expect(JSONWriter(form: .compact).write(try #require(sut).json) == """
            {"change":"replaced","fields":[{"change":"changed","field":"b"},{"change":"added","field":"c"},\
            {"change":"removed","field":"\u{E9}"}],"id":"a"}
            """)
    }
    
    @Test("a changed array of objects each with an entity lists the entities gained and lost", arguments: entityCases)
    func listsEntities(old: String, new: String, gains: [String]?, loses: [String]?) throws {
        // Given
        let before = try record(#"{"id": "e", "participants": \#(old)}"#)
        let after = try record(#"{"id": "e", "participants": \#(new)}"#)
        
        // When
        let sut = RecordChange(id: "e", old: before, new: after)
        
        // Then
        guard case let .replaced(_, fields) = try #require(sut),
            case let .changed(_, entities) = try #require(fields.first)
        else {
            Issue.record("not a changed field")
            return
        }
        #expect(entities?.gains == gains)
        #expect(entities?.loses == loses)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func record(_ text: String) throws -> Record {
        guard case let .object(object) = try parser.parse(text) else { throw JSONParseError.syntax(offset: 0) }
        
        return try #require(Record(object))
    }
}
