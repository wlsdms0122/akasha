//
//  WhoQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Who Question Tests")
struct WhoQuestionTests {
    // MARK: - Property
    /// Orin hears of the feast from Mara at the start of year 12, learns that it happened at the start of year 13, and
    /// forgets it at the start of year 20.
    private static let world = QuestionFixture.world + [
        #"{"type": "entity", "id": "orin", "kind": "person"}"#,
        TimeFixture.event("ev_tell", TimeFixture.year(12) + #"""
            , "effects": [{"kind": "learns", "entity": "orin", "of": "ev_feast", "from": "mara"}]
            """#),
        TimeFixture.event("ev_hear", TimeFixture.year(13) + #"""
            , "effects": [{"kind": "learns", "entity": "orin", "that": {"did": {"event": "ev_feast"}}}]
            """#),
        TimeFixture.event("ev_forget", TimeFixture.year(20) + #"""
            , "effects": [{"kind": "learns", "entity": "orin", "of": "ev_feast", "ends": true}]
            """#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an event has its participants, its involves and each knower with its ways and stops")
    func answersEvent() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = WhoQuestion(try fixture.input(#"{"event": "ev_feast"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"participants": [{"entity": "mara"}], "involves": [],
             "knowers": [{"entity": "mara", "ways": [{"way": "participant", "event": "ev_feast"},
                                                     {"way": "tells", "event": "ev_tell"}], "stops": []},
                         {"entity": "orin", "ways": [{"way": "learns", "event": "ev_tell"}], "stops": ["ev_forget"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a did of an event is known by its own ways and by the ways of knowing the event, listed with of")
    func answersDid() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = WhoQuestion(try fixture.input(#"{"that": {"did": {"event": "ev_feast"}}}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"knowers": [{"entity": "mara", "ways": [{"way": "participant", "event": "ev_feast", "of": "ev_feast"},
                                                     {"way": "tells", "event": "ev_tell", "of": "ev_feast"}],
                          "stops": []},
                         {"entity": "orin", "ways": [{"way": "learns", "event": "ev_hear"},
                                                     {"way": "learns", "event": "ev_tell", "of": "ev_feast"}],
                          "stops": ["ev_forget"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("neither or both of event and that, and an entity in place of the event, refuse")
    func refusesInput() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = fixture
        
        // When
        let neither = sut.asked("who", "{}", in: world)
        let both = sut.asked("who", #"{"event": "ev_feast", "that": {"did": {"event": "ev_feast"}}}"#, in: world)
        let entity = sut.asked("who", #"{"event": "mara"}"#, in: world)
        
        // Then
        #expect(neither == fixture.refusal([("", .form)]))
        #expect(both == fixture.refusal([("", .form)]))
        #expect(entity == fixture.refusal([("/event", .mismatch)]))
    }
    
    @Test("in a branch the event does not hold in, it has no participants and is not known by taking part")
    func answersBranches() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            #"{"type": "branch", "id": "h0"}"#,
            #"{"type": "branch", "id": "h1"}"#,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            TimeFixture.event(
                "ev_secret",
                TimeFixture.year(20) + #", "branches": ["h0"], "participants": [{"entity": "mara"}]"#
            )
        ]
        let sut = fixture
        
        // When
        let answer = sut.asked("who", #"{"event": "ev_secret"}"#, in: try fixture.world(records))
        
        // Then
        let expected = try fixture.expected(#"""
            {"branches": [{"branch": "h0", "participants": [{"entity": "mara"}], "involves": [],
                           "knowers": [{"entity": "mara", "ways": [{"way": "participant", "event": "ev_secret",
                                                                    "branch": "h0"}], "stops": []}]},
                          {"branch": "h1", "knowers": []}]}
            """#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
