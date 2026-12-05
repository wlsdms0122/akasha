//
//  FluentReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Fluent Reader Tests")
struct FluentReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person", "attributes": {"mood": "calm"}}"#
    private static let orin = #"{"type": "entity", "id": "orin", "kind": "person"}"#
    /// Mara's mood turns `"sad"`.
    private static let saddening = #"""
        "effects": [{"kind": "attribute", "entity": "mara", "key": "mood", "value": "sad"}]
        """#
    private static let present = #""participants": [{"entity": "mara"}]"#
    
    private let fixture = TimeFixture()
    private let parser = JSONParser()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a fluent turns at an event that exists before and after where the batch moves its change")
    func readsMovedChange() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            FluentReaderTests.mara,
            TimeFixture.event("ev_set", "\(TimeFixture.day(5)), \(FluentReaderTests.saddening)"),
            TimeFixture.event("ev_x", "\(TimeFixture.day(3)), \(FluentReaderTests.present)")
        ]
        let after = [
            before[0],
            before[1],
            TimeFixture.event("ev_set", "\(TimeFixture.day(1)), \(FluentReaderTests.saddening)"),
            before[3]
        ]
        let sut = try reader(before, after)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        let read = write(changes)
        let want = try expected(#"""
            [{"event": "ev_x", "holds": {"fluent": \#(mood("calm")), "at": "ev_x"}, "old": "true", "new": "false"},
             {"event": "ev_x", "holds": {"fluent": \#(mood("sad")), "at": "ev_x"}, "old": "false", "new": "true"}]
            """#)
        #expect(read == want)
    }
    
    @Test("knowing an event turns false to true where the batch adds a learning before the event")
    func readsAddedLearning() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            FluentReaderTests.mara,
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_x", "\(TimeFixture.day(5)), \(FluentReaderTests.present)"),
            TimeFixture.event("ev_z", TimeFixture.day(9)),
            TimeFixture.statement(
                "st_not",
                #"{"not": {"knows": {"entity": "mara", "event": "ev_a", "at": "ev_z"}}}"#
            )
        ]
        let after = before + [
            TimeFixture.event("ev_l", #"""
                \#(TimeFixture.day(3)), "effects": [{"kind": "learns", "entity": "mara", "of": "ev_a"}]
                """#),
            TimeFixture.event("ev_f", #"""
                \#(TimeFixture.day(7)), "effects": [{"kind": "learns", "entity": "mara", "of": "ev_a", "ends": true}]
                """#)
        ]
        let sut = try reader(before, after)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        let read = write(changes)
        let want = try expected(#"""
            [{"event": "ev_x", "holds": {"knows": {"entity": "mara", "event": "ev_a", "at": "ev_x"}},
              "old": "false", "new": "true"}]
            """#)
        #expect(read == want)
    }
    
    @Test("believing turns open to false where the batch adds a belief that ends before the event")
    func readsEndedBelief() throws {
        // Given
        let well = #"{"text": "the well is dry"}"#
        let before = [
            TimeFixture.calendar,
            FluentReaderTests.mara,
            FluentReaderTests.orin,
            TimeFixture.event("ev_s", #"""
                \#(TimeFixture.day(2)), "effects": [{"kind": "says", "entity": "orin",
                "claim": {"believes": {"entity": "mara", "that": \#(well), "at": "ev_x"}}}]
                """#),
            TimeFixture.event("ev_x", "\(TimeFixture.day(5)), \(FluentReaderTests.present)")
        ]
        let after = before + [
            TimeFixture.event("ev_e", #"""
                \#(TimeFixture.day(3)), "effects": [{"kind": "believes", "entity": "mara", "claim": \#(well),
                "ends": true}]
                """#)
        ]
        let sut = try reader(before, after)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        let read = write(changes)
        let want = try expected(#"""
            [{"event": "ev_x", "holds": {"believes": {"entity": "mara", "that": \#(well), "at": "ev_x"}},
              "old": "open", "new": "false"}]
            """#)
        #expect(read == want)
    }
    
    @Test("knowing an event or a proposition that names an event only one world holds is left out")
    func leavesOutOneSidedEvent() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            FluentReaderTests.mara,
            TimeFixture.event("ev_x", "\(TimeFixture.day(5)), \(FluentReaderTests.present)")
        ]
        let after = before + [
            TimeFixture.event("ev_n", #"""
                \#(TimeFixture.day(2)), "participants": [{"entity": "mara"}],
                "effects": [{"kind": "attribute", "entity": "mara", "key": "mood", "value": "sad"},
                            {"kind": "learns", "entity": "mara", "that": {"did": {"entity": "mara", "event": "ev_n"}}}]
                """#)
        ]
        let sut = try reader(before, after)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        let read = write(changes)
        let want = try expected(#"""
            [{"event": "ev_x", "holds": {"fluent": \#(mood("calm")), "at": "ev_x"}, "old": "true", "new": "false"},
             {"event": "ev_x", "holds": {"fluent": \#(mood("sad")), "at": "ev_x"}, "old": "false", "new": "true"}]
            """#)
        #expect(read == want)
    }
    
    @Test("entries are ordered by event and then by the proposition in the compact form")
    func ordersEntries() throws {
        // Given
        let marked = #""effects": [{"kind": "relation", "a": "orin", "relation": "ward", "b": "mara"}]"#
        let before = [
            TimeFixture.calendar,
            FluentReaderTests.mara,
            FluentReaderTests.orin,
            TimeFixture.event("ev_y", "\(TimeFixture.day(3)), \(FluentReaderTests.present)"),
            TimeFixture.event("ev_x", "\(TimeFixture.day(4)), \(FluentReaderTests.present)"),
            TimeFixture.event("ev_set", "\(TimeFixture.day(5)), \(FluentReaderTests.saddening)"),
            TimeFixture.event("ev_ward", "\(TimeFixture.day(6)), \(marked)")
        ]
        let after = Array(before.prefix(5)) + [
            TimeFixture.event("ev_set", "\(TimeFixture.day(1)), \(FluentReaderTests.saddening)"),
            TimeFixture.event("ev_ward", "\(TimeFixture.day(2)), \(marked)")
        ]
        let sut = try reader(before, after)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        let ward = #"{"relation": {"a": "orin", "relation": "ward", "b": "mara"}}"#
        let read = write(changes)
        let want = try expected(#"""
            [{"event": "ev_x", "holds": {"fluent": \#(mood("calm")), "at": "ev_x"}, "old": "true", "new": "false"},
             {"event": "ev_x", "holds": {"fluent": \#(mood("sad")), "at": "ev_x"}, "old": "false", "new": "true"},
             {"event": "ev_x", "holds": {"fluent": \#(ward), "at": "ev_x"}, "old": "open", "new": "true"},
             {"event": "ev_y", "holds": {"fluent": \#(mood("calm")), "at": "ev_y"}, "old": "true", "new": "false"},
             {"event": "ev_y", "holds": {"fluent": \#(mood("sad")), "at": "ev_y"}, "old": "false", "new": "true"},
             {"event": "ev_y", "holds": {"fluent": \#(ward), "at": "ev_y"}, "old": "open", "new": "true"}]
            """#)
        #expect(read == want)
    }
    
    @Test("in a world with branches, each branch is read and its entries hold it, ordered by it last")
    func readsBranches() throws {
        // Given
        let branches = [#"{"type": "branch", "id": "br_a"}"#, #"{"type": "branch", "id": "br_b"}"#]
        let before = [TimeFixture.calendar, FluentReaderTests.mara] + branches + [
            TimeFixture.event("ev_set", "\(TimeFixture.day(5)), \(FluentReaderTests.saddening)"),
            TimeFixture.event("ev_x", "\(TimeFixture.day(3)), \(FluentReaderTests.present)"),
            TimeFixture.event("ev_v", #"\#(TimeFixture.day(4)), "branches": ["br_b"], \#(FluentReaderTests.present)"#)
        ]
        let after = Array(before.prefix(4)) + [
            TimeFixture.event("ev_set", "\(TimeFixture.day(1)), \(FluentReaderTests.saddening)"),
            before[5],
            before[6]
        ]
        let sut = try reader(before, after)
        
        // When
        let changes = sut.changes(in: ["br_a", "br_b"])
        
        // Then
        let calm = mood("calm")
        let sad = mood("sad")
        let read = write(changes)
        let want = try expected(#"""
            [{"event": "ev_v", "holds": {"fluent": \#(calm), "at": "ev_v"}, "old": "true", "new": "false",
              "branch": "br_b"},
             {"event": "ev_v", "holds": {"fluent": \#(sad), "at": "ev_v"}, "old": "false", "new": "true",
              "branch": "br_b"},
             {"event": "ev_x", "holds": {"fluent": \#(calm), "at": "ev_x"}, "old": "true", "new": "false",
              "branch": "br_a"},
             {"event": "ev_x", "holds": {"fluent": \#(calm), "at": "ev_x"}, "old": "true", "new": "false",
              "branch": "br_b"},
             {"event": "ev_x", "holds": {"fluent": \#(sad), "at": "ev_x"}, "old": "false", "new": "true",
              "branch": "br_a"},
             {"event": "ev_x", "holds": {"fluent": \#(sad), "at": "ev_x"}, "old": "false", "new": "true",
              "branch": "br_b"}]
            """#)
        #expect(read == want)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func reader(_ before: [String], _ after: [String]) throws -> FluentReader {
        FluentReader(before: try history(before), after: try history(after))
    }
    
    private func history(_ texts: [String]) throws -> WorldHistory {
        try CanonValidator().time(try fixture.canon(texts))
    }
    
    /// Mara's mood fluent with `value`.
    private func mood(_ value: String) -> String {
        #"{"attribute": {"entity": "mara", "key": "mood", "value": "\#(value)"}}"#
    }
    
    private func write(_ changes: [FluentEntry]) -> String {
        writer.write(.array(changes.map(\.json)))
    }
    
    private func expected(_ text: String) throws -> String {
        writer.write(try parser.parse(Array(text.utf8)))
    }
}
