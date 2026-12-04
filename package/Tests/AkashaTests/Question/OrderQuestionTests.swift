//
//  OrderQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Order Question Tests")
struct OrderQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two events are before, after or open", arguments: [
        ("ev_birth", "ev_feast", "before"),
        ("ev_death", "ev_feast", "after"),
        ("ev_feast", "ev_late", "open")
    ])
    func answersOrder(first: String, second: String, order: String) throws {
        // Given
        let world = try fixture.world(QuestionFixture.world + [TimeFixture.event("ev_late", "")])
        let sut = OrderQuestion(try fixture.input(#"{"a": "\#(first)", "b": "\#(second)"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        #expect(answer == (try fixture.expected(#"{"order": "\#(order)"}"#)))
    }
    
    @Test("an event the world does not hold and an id of another type refuse")
    func refusesEvents() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let answer = sut.asked("order", #"{"a": "inn", "b": "ev_none"}"#, in: world)
        
        // Then
        #expect(answer == fixture.refusal([("/a", .mismatch), ("/b", .absent)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
