//
//  RecordQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Record Question Tests")
struct RecordQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an event is answered as written with the ranges of its start and of its end")
    func answersEvent() throws {
        // Given
        let world = try fixture.world()
        let sut = RecordQuestion(try fixture.input(#"{"id": "ev_feast"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let hour = #"{"year": 11, "month": 2, "day": 1, "hour": 0}"#
        let range = #"{"earliest": \#(hour), "latest": \#(hour)}"#
        let record = try #require(world.canon.record("ev_feast")).object
        let expected = try fixture.expected(#"""
            {"record": \#(JSONWriter(form: .compact).write(.object(record))), "start": \#(range), "end": \#(range)}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an id the world does not hold, a missing id and an extra field refuse")
    func refusesId() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let absent = sut.asked("record", #"{"id": "ev_none"}"#, in: world)
        let missing = sut.asked("record", #"{"name": "ev_feast", "id": 3}"#, in: world)
        
        // Then
        #expect(absent == fixture.refusal([("/id", .absent)]))
        #expect(missing == fixture.refusal([("/id", .form), ("/name", .extra)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
