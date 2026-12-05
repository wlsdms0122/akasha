//
//  OpenChangeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Open Change Reader Tests")
struct OpenChangeReaderTests {
    // MARK: - Property
    private static let orin = #"{"type": "entity", "id": "orin", "kind": "person"}"#
    /// Orin tells a tale nobody can judge in year 12.
    private static let tale = TimeFixture.event("ev_tale", TimeFixture.year(12) + #"""
        , "effects": [{"kind": "says", "entity": "orin", "claim": {"text": "the well is cursed"}}]
        """#)
    private static let later = TimeFixture.event("ev_later", #""time": {"after": "ev_feast"}"#)
    private static let branches = [#"{"type": "branch", "id": "br_a"}"#, #"{"type": "branch", "id": "br_b"}"#]
    
    private let fixture = QuestionFixture()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("questions only the world after has are opened and those only the world before has are closed, in order")
    func readsOpenedAndClosed() throws {
        // Given
        let before = try fixture.world(QuestionFixture.world + [Self.orin, Self.tale])
        let after = try fixture.world(QuestionFixture.world + [
            Self.orin,
            #"{"type": "open", "id": "op_heir", "question": "Who is the heir?", "about": ["mara"]}"#,
            Self.later
        ])
        let sut = OpenChangeReader(before: before, after: after)
        
        // When
        let changes = writer.write(.array(sut.changes(in: [nil]).map(\.json)))
        
        // Then
        let expected = try fixture.expected(#"""
            [{"question": {"kind": "undecided", "id": "op_heir"}, "change": "opened"},
             {"question": {"kind": "time", "event": "ev_later"}, "change": "opened"},
             {"question": {"kind": "claim", "claim": "ev_tale/0"}, "change": "closed"}]
            """#)
        #expect(changes == expected)
    }
    
    @Test("a question kept by kind and key is not listed, though its entry changes")
    func keepsSameKey() throws {
        // Given
        let before = try fixture.world(QuestionFixture.world + [Self.orin, Self.tale])
        let after = try fixture.world(QuestionFixture.world + [
            Self.orin,
            TimeFixture.event("ev_tale", TimeFixture.year(13) + #"""
                , "effects": [{"kind": "says", "entity": "orin", "claim": {"text": "the well is dry"}}]
                """#)
        ])
        let sut = OpenChangeReader(before: before, after: after)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        #expect(changes.isEmpty)
    }
    
    @Test("in a world with branches, each branch is compared on its own and entries are ordered by branch last")
    func readsBranches() throws {
        // Given
        let before = try fixture.world(QuestionFixture.world + [Self.orin])
        let after = try fixture.world(QuestionFixture.world + Self.branches + [
            Self.orin,
            TimeFixture.event("ev_later", #""time": {"after": "ev_feast"}, "branches": ["br_b"]"#),
            TimeFixture.event("ev_tale", TimeFixture.year(12) + #"""
                , "effects": [{"kind": "says", "entity": "orin", "claim": {"text": "the well is cursed"}}]
                """#)
        ])
        let sut = OpenChangeReader(before: before, after: after)
        
        // When
        let changes = writer.write(.array(sut.changes(in: ["br_a", "br_b"]).map(\.json)))
        
        // Then
        let expected = try fixture.expected(#"""
            [{"question": {"kind": "time", "event": "ev_later"}, "change": "opened", "branch": "br_b"},
             {"question": {"kind": "claim", "claim": "ev_tale/0"}, "change": "opened", "branch": "br_a"},
             {"question": {"kind": "claim", "claim": "ev_tale/0"}, "change": "opened", "branch": "br_b"}]
            """#)
        #expect(changes == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
