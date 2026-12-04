//
//  AgeQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Age Question Tests")
struct AgeQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the ages at an anchor or over a time are the least and the most, null with no stage there", arguments: [
        (#""ev_feast""#, #"{"least": 10, "most": 10}"#),
        (#"{"at": {"year": 11}}"#, #"{"least": 9, "most": 10}"#),
        (#"{"at": {"year": 40}}"#, "null"),
        (#"{"after": "ev_death", "offset": {"year": 1}}"#, "null")
    ])
    func answersAges(at: String, ages: String) throws {
        // Given
        let world = try fixture.world()
        let sut = AgeQuestion(try fixture.input(#"{"entity": "mara", "at": \#(at)}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        #expect(answer == (try fixture.expected(#"{"ages": \#(ages)}"#)))
    }
    
    @Test("a stage naming no start of the entity, and an entity that is an event, refuse")
    func refusesStage() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let stage = sut.asked("age", #"{"entity": "mara", "stage": "ev_feast", "at": "ev_feast"}"#, in: world)
        let entity = sut.asked("age", #"{"entity": "ev_feast", "at": "ev_feast"}"#, in: world)
        let missing = sut.asked("age", #"{"entity": "mara"}"#, in: world)
        
        // Then
        #expect(stage == fixture.refusal([("/stage", .mismatch)]))
        #expect(entity == fixture.refusal([("/entity", .mismatch)]))
        #expect(missing == fixture.refusal([("/at", .missing)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
