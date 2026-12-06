//
//  SearchQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Search Question Tests")
struct SearchQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a record whose id and name equal the text ranks with every match counted, as a reference answer")
    func answersName() throws {
        // Given
        let world = try fixture.world()
        let sut = SearchQuestion(try fixture.input(#"{"text": "MARA"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"{"reference": true, "hits": [{"id": "mara", "score": 26}]}"#)
        #expect(answer == expected)
    }
    
    @Test("hits of one score are ordered by id and cut at the limit")
    func answersLimit() throws {
        // Given
        let world = try fixture.world()
        let sut = SearchQuestion(try fixture.input(#"{"text": "ev", "limit": 2}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"reference": true, "hits": [{"id": "ev_birth", "score": 3}, {"id": "ev_death", "score": 3}]}
            """#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
