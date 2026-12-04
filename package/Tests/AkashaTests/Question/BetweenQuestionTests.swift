//
//  BetweenQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Between Question Tests")
struct BetweenQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the length from one point to another is written as its bounds in hours")
    func answersLength() throws {
        // Given
        let world = try fixture.world()
        let input = #"{"from": "ev_birth", "to": {"event": "ev_feast", "point": "end"}}"#
        let sut = BetweenQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"least": {"value": 22343, "strict": true}, "most": {"value": 22345, "strict": true}}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an anchor naming an entity, or naming a mark outside truth, refuses")
    func refusesAnchor() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let entity = sut.asked("between", #"{"from": "mara", "to": "ev_feast"}"#, in: world)
        let mark = sut.asked("between", #"{"from": {"mark": "scene"}}"#, in: world)
        
        // Then
        #expect(entity == fixture.refusal([("/from", .mismatch)]))
        #expect(mark == fixture.refusal([("/from", .form), ("/to", .missing)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
