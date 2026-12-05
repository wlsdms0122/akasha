//
//  OpenListQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Open List Question Tests")
struct OpenListQuestionTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let orin = #"{"type": "entity", "id": "orin", "kind": "person"}"#
    /// The heir is left undecided, an event lies some time after the feast, and Orin tells a tale nobody can judge.
    private static let undecidedWorld = QuestionFixture.world + [
        orin,
        #"{"type": "open", "id": "op_heir", "question": "Who is the heir?", "about": ["mara"]}"#,
        TimeFixture.event("ev_later", #""time": {"after": "ev_feast"}"#),
        TimeFixture.event("ev_tale", TimeFixture.year(12) + #"""
            , "effects": [{"kind": "says", "entity": "orin", "claim": {"text": "the well is cursed"}}]
            """#)
    ]
    /// Mara takes part in the feast in year 11. Orin tells Mara of it in year 12 and acts on Mara having been there in
    /// years 12 and 14; Mara tells Orin of it in year 13.
    private static let sourceWorld = [TimeFixture.calendar, mara, orin] + [
        TimeFixture.event("ev_feast", TimeFixture.year(11) + #", "participants": [{"entity": "mara"}]"#),
        TimeFixture.event("ev_tell", TimeFixture.year(12) + #"""
            , "effects": [{"kind": "learns", "entity": "mara", "of": "ev_feast", "from": "orin"}]
            """#),
        TimeFixture.event("ev_act_early", TimeFixture.year(12) + #"""
            , "uses": [{"entity": "orin", "that": {"did": {"entity": "mara", "event": "ev_feast"}}}]
            """#),
        TimeFixture.event("ev_recount", TimeFixture.year(13) + #"""
            , "effects": [{"kind": "learns", "entity": "orin", "of": "ev_feast", "from": "mara"}]
            """#),
        TimeFixture.event("ev_act", TimeFixture.year(14) + #"""
            , "uses": [{"entity": "orin", "that": {"did": {"entity": "mara", "event": "ev_feast"}}}]
            """#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an open record, an event with an unbounded start and an open claim are listed in the order of their kinds")
    func listsUndecidedTimeAndClaim() throws {
        // Given
        let world = try fixture.world(Self.undecidedWorld)
        let sut = OpenListQuestion(try fixture.input("{}", in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"questions": [{"kind": "undecided", "id": "op_heir"},
                           {"kind": "time", "event": "ev_later"},
                           {"kind": "claim", "claim": "ev_tale/0"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a telling or acting with no source surely before it is listed, and one with a source is not")
    func listsSource() throws {
        // Given
        let world = try fixture.world(Self.sourceWorld)
        let sut = OpenListQuestion(try fixture.input("{}", in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"questions": [{"kind": "source", "entity": "orin", "event": "ev_feast", "by": ["ev_tell"]},
                           {"kind": "source", "entity": "orin",
                            "that": {"did": {"entity": "mara", "event": "ev_feast"}}, "by": ["ev_act_early"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a telling after a stop of knowing with no later source is listed")
    func listsSourceAfterStop() throws {
        // Given
        let world = try fixture.world([TimeFixture.calendar, Self.mara, Self.orin] + [
            TimeFixture.event("ev_feast", TimeFixture.year(11) + #", "participants": [{"entity": "mara"}]"#),
            TimeFixture.event("ev_forget", TimeFixture.year(12) + #"""
                , "effects": [{"kind": "learns", "entity": "mara", "of": "ev_feast", "ends": true}]
                """#),
            TimeFixture.event("ev_recount", TimeFixture.year(13) + #"""
                , "effects": [{"kind": "learns", "entity": "orin", "of": "ev_feast", "from": "mara"}]
                """#)
        ])
        let sut = OpenListQuestion(try fixture.input("{}", in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"questions": [{"kind": "source", "entity": "mara", "event": "ev_feast", "by": ["ev_recount"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("two stays nearer than the known-way time of the routes between their places are listed")
    func listsWay() throws {
        // Given
        let world = try fixture.world([TimeFixture.calendar, Self.mara] + [
            #"{"type": "entity", "id": "town", "kind": "place"}"#,
            #"{"type": "entity", "id": "inn", "kind": "place", "within": "town"}"#,
            #"{"type": "entity", "id": "ford", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            #"{"type": "route", "id": "rt_a", "a": "inn", "b": "ford", "travel": {"day": 2}}"#,
            #"{"type": "route", "id": "rt_b", "a": "keep", "b": "ford", "travel": {"day": 2}}"#,
            TimeFixture.event("ev_a", TimeFixture.day(1) + #", "place": "inn", "participants": [{"entity": "mara"}]"#),
            TimeFixture.event("ev_b", TimeFixture.day(2) + #", "place": "keep", "participants": [{"entity": "mara"}]"#),
            TimeFixture.event("ev_c", TimeFixture.day(9) + #", "place": "keep", "participants": [{"entity": "mara"}]"#)
        ])
        let sut = OpenListQuestion(try fixture.input("{}", in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"questions": [{"kind": "way", "entity": "mara", "places": ["inn", "keep"],
                            "trips": [{"stays": ["ev_a", "ev_b"], "gap": {"value": 48, "strict": true}}],
                            "known": 96}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a route of one branch gives a known-way time in that branch alone")
    func listsWayInBranch() throws {
        // Given
        let world = try fixture.world([TimeFixture.calendar, Self.mara] + [
            #"{"type": "entity", "id": "inn", "kind": "place"}"#,
            #"{"type": "entity", "id": "ford", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            #"{"type": "route", "id": "rt_a", "a": "inn", "b": "ford", "travel": {"day": 2}}"#,
            #"{"type": "route", "id": "rt_b", "a": "keep", "b": "ford", "travel": {"day": 2}, "branches": ["br_b"]}"#,
            TimeFixture.event("ev_a", TimeFixture.day(1) + #", "place": "inn", "participants": [{"entity": "mara"}]"#),
            TimeFixture.event("ev_b", TimeFixture.day(2) + #", "place": "keep", "participants": [{"entity": "mara"}]"#)
        ])
        let sut = fixture
        
        // When
        let answer = sut.asked("open", "{}", in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"branches": [{"branch": "br_a", "questions": []},
                          {"branch": "br_b", "questions": [{"kind": "way", "entity": "mara", "places": ["inn", "keep"],
                            "trips": [{"stays": ["ev_a", "ev_b"], "gap": {"value": 48, "strict": true}}],
                            "known": 96}]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("in a world with branches, the questions are listed in each branch")
    func listsBranches() throws {
        // Given
        let world = try fixture.world(QuestionFixture.world + [
            Self.orin,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            TimeFixture.event("ev_tale", TimeFixture.year(12) + #"""
                , "branches": ["br_b"],
                "effects": [{"kind": "says", "entity": "orin", "claim": {"text": "the well is cursed"}}]
                """#)
        ])
        let sut = fixture
        
        // When
        let answer = sut.asked("open", "{}", in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"branches": [{"branch": "br_a", "questions": []},
                          {"branch": "br_b", "questions": [{"kind": "claim", "claim": "ev_tale/0"}]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an input with a field the question does not take is refused")
    func refusesExtra() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let answer = sut.asked("open", #"{"entity": "mara"}"#, in: world)
        
        // Then
        #expect(answer == sut.refusal([("/entity", .extra)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
