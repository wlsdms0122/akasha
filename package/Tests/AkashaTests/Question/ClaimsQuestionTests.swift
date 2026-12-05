//
//  ClaimsQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Claims Question Tests")
struct ClaimsQuestionTests {
    // MARK: - Property
    /// Orin says at the start of year 12 that the feast happened and that Mara died before she was born; Mara comes to
    /// believe the feast happened at the start of year 13 and gives it up at the start of year 14.
    private static let world = QuestionFixture.world + [
        #"{"type": "entity", "id": "orin", "kind": "person"}"#,
        TimeFixture.event("ev_say", TimeFixture.year(12) + #"""
            , "effects": [{"kind": "says", "entity": "orin", "claim": {"did": {"event": "ev_feast"}}},
                          {"kind": "says", "entity": "orin", "claim": {"precedes": {"a": "ev_death", "b": "ev_birth"}}}]
            """#),
        TimeFixture.event("ev_doubt", TimeFixture.year(13) + #"""
            , "effects": [{"kind": "believes", "entity": "mara", "claim": {"did": {"event": "ev_feast"}}}]
            """#),
        TimeFixture.event("ev_give", TimeFixture.year(14) + #"""
            , "effects": [{"kind": "believes", "entity": "mara", "claim": {"did": {"event": "ev_feast"}}, "ends": true}]
            """#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("every claim is listed by name with its entity, its truth and, for a belief, the events giving it up")
    func answersEveryClaim() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = ClaimsQuestion(try fixture.input("{}", in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"claims": [{"claim": "ev_doubt/0", "entity": "mara", "truth": "true", "stops": ["ev_give"]},
                        {"claim": "ev_say/0", "entity": "orin", "truth": "true"},
                        {"claim": "ev_say/1", "entity": "orin", "truth": "false"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("given an entity, only the claims of its effects are listed")
    func answersEntity() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = ClaimsQuestion(try fixture.input(#"{"entity": "mara"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"claims": [{"claim": "ev_doubt/0", "entity": "mara", "truth": "true", "stops": ["ev_give"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an entity the world does not hold, an event in its place and an extra field refuse")
    func refusesInput() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = fixture
        
        // When
        let absent = sut.asked("claims", #"{"entity": "nobody"}"#, in: world)
        let event = sut.asked("claims", #"{"entity": "ev_say"}"#, in: world)
        let extra = sut.asked("claims", #"{"who": "mara"}"#, in: world)
        
        // Then
        #expect(absent == fixture.refusal([("/entity", .absent)]))
        #expect(event == fixture.refusal([("/entity", .mismatch)]))
        #expect(extra == fixture.refusal([("/who", .extra)]))
    }
    
    @Test("each branch lists the claims of its events, each with its truth there")
    func answersBranches() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            #"{"type": "branch", "id": "h0"}"#,
            #"{"type": "branch", "id": "h1"}"#,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            TimeFixture.event("ev_death", TimeFixture.year(30) + #", "branches": ["h0"]"#),
            TimeFixture.event("ev_say", TimeFixture.year(20) + #"""
                , "branches": ["h0"],
                "effects": [{"kind": "says", "entity": "mara", "claim": {"did": {"event": "ev_death"}}}]
                """#),
            TimeFixture.event("ev_rumor", TimeFixture.year(20) + #"""
                , "effects": [{"kind": "says", "entity": "mara", "claim": {"did": {"event": "ev_death"}}}]
                """#)
        ]
        let sut = fixture
        
        // When
        let answer = sut.asked("claims", "{}", in: try fixture.world(records))
        
        // Then
        let expected = try fixture.expected(#"""
            {"branches": [{"branch": "h0", "claims": [{"claim": "ev_rumor/0", "entity": "mara", "truth": "true"},
                                                      {"claim": "ev_say/0", "entity": "mara", "truth": "true"}]},
                          {"branch": "h1", "claims": [{"claim": "ev_rumor/0", "entity": "mara", "truth": "false"}]}]}
            """#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
