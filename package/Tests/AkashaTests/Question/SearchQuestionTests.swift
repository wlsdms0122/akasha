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
        let expected = try fixture.expected(#"{"exact": false, "hits": [{"id": "mara", "score": 26}]}"#)
        #expect(answer == expected)
    }
    
    @Test("hits of one score are ordered by id, every one of them without a page")
    func answersEveryHit() throws {
        // Given
        let world = try fixture.world()
        let sut = SearchQuestion(try fixture.input(#"{"text": "ev"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"exact": false, "hits": [{"id": "ev_birth", "score": 3}, {"id": "ev_death", "score": 3},
             {"id": "ev_feast", "score": 3}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a page cuts the hits and says how many follow")
    func answersPage() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let answer = sut.asked("search", #"{"text": "ev", "page": {"size": 2}}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"exact": false, "hits": [{"id": "ev_birth", "score": 3}, {"id": "ev_death", "score": 3}], "more": 1}
            """#)
        #expect(answer == expected)
    }
    
    @Test("limit is a member search does not take")
    func refusesLimit() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let answer = sut.asked("search", #"{"text": "ev", "limit": 2}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"refused": {"phase": "question", "reasons": [{"field": "/limit", "problem": "extra"}]}}
            """#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
