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
