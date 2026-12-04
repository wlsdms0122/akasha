//
//  StagesQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Stages Question Tests")
struct StagesQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each stage has its start, the stop it continues, its stops and its lived stretches")
    func answersStages() throws {
        // Given
        let records = QuestionFixture.world + [
            TimeFixture.event(
                "ev_return",
                TimeFixture.year(35) + #", "effects": [{"kind": "exists", "entity": "mara", "from": "ev_death"}]"#
            ),
            TimeFixture.event(
                "ev_sleep",
                TimeFixture.year(36) + #", "participants": [{"entity": "mara", "lived": {"day": 1}}]"#
            )
        ]
        let world = try fixture.world(records)
        let sut = StagesQuestion(try fixture.input(#"{"entity": "mara"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stages": [{"start": "ev_birth", "from": null, "stops": ["ev_death"], "lived": []},
                        {"start": "ev_return", "from": "ev_death", "stops": [], "lived": ["ev_sleep"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an entity with no exists effect has one stage whose start is not recorded")
    func answersWholeTime() throws {
        // Given
        let world = try fixture.world()
        let sut = StagesQuestion(try fixture.input(#"{"entity": "inn"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"{"stages": [{"start": null, "from": null, "stops": [], "lived": []}]}"#)
        #expect(answer == expected)
    }
    
    @Test("an entity the world does not hold and an event in its place refuse")
    func refusesEntity() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let absent = sut.asked("stages", #"{"entity": "nobody"}"#, in: world)
        let event = sut.asked("stages", #"{"entity": "ev_birth"}"#, in: world)
        
        // Then
        #expect(absent == fixture.refusal([("/entity", .absent)]))
        #expect(event == fixture.refusal([("/entity", .mismatch)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
