//
//  WhereQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Where Question Tests")
struct WhereQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a stay that holds the point makes its place and every place containing it true")
    func answersStay() throws {
        // Given
        let world = try fixture.world()
        let sut = WhereQuestion(try fixture.input(#"{"entity": "mara", "at": "ev_feast"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"places": [{"place": "city", "truth": "true", "stays": ["ev_feast"]},
                        {"place": "inn", "truth": "true", "stays": ["ev_feast"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a stay at some instant of a time makes its place true over that time")
    func answersTime() throws {
        // Given
        let world = try fixture.world()
        let sut = WhereQuestion(try fixture.input(#"{"entity": "mara", "at": {"at": {"year": 11}}}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"places": [{"place": "city", "truth": "true", "stays": ["ev_feast"]},
                        {"place": "inn", "truth": "true", "stays": ["ev_feast"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a stay that may or may not hold a time makes its place open, and none holding it gives no place")
    func answersOpen() throws {
        // Given
        let visit = TimeFixture.event("ev_visit", #"""
            "time": {"at": {"year": 12}}, "place": "inn", "participants": [{"entity": "mara"}]
            """#)
        let world = try fixture.world(QuestionFixture.world + [visit])
        let sut = (
            during: WhereQuestion(
                try fixture.input(#"{"entity": "mara", "at": {"at": {"year": 12, "month": 2}}}"#, in: world)
            ),
            before: WhereQuestion(try fixture.input(#"{"entity": "mara", "at": "ev_birth"}"#, in: world))
        )
        
        // When
        let during = try fixture.answer(of: sut.during)
        let before = try fixture.answer(of: sut.before)
        
        // Then
        let expected = try fixture.expected(#"""
            {"places": [{"place": "city", "truth": "open", "stays": ["ev_visit"]},
                        {"place": "inn", "truth": "open", "stays": ["ev_visit"]}]}
            """#)
        #expect(during == expected)
        #expect(before == (try fixture.expected(#"{"places": []}"#)))
    }
    
    @Test("a missing entity and a place in its place refuse")
    func refusesEntity() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let missing = sut.asked("where", #"{"at": "ev_feast"}"#, in: world)
        let place = sut.asked("where", #"{"entity": "inn", "at": "inn"}"#, in: world)
        
        // Then
        #expect(missing == fixture.refusal([("/entity", .missing)]))
        #expect(place == fixture.refusal([("/at", .mismatch)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
