//
//  FindQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Find Question Tests")
struct FindQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("every record whose id, name or alias contains the text is found, in id order", arguments: [
        ("the weaver", #"["mara"]"#),
        ("Mara", #"["mara"]"#),
        ("ev_", #"["ev_birth", "ev_death", "ev_feast"]"#),
        ("Weaver", "[]")
    ])
    func findsText(text: String, ids: String) throws {
        // Given
        let world = try fixture.world()
        let sut = FindQuestion(try fixture.input(#"{"text": "\#(text)"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        #expect(answer == (try fixture.expected(#"{"ids": \#(ids)}"#)))
    }
    
    @Test("a missing text and a text that is not a string refuse")
    func refusesText() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let missing = sut.asked("find", "{}", in: world)
        let number = sut.asked("find", #"{"text": 1}"#, in: world)
        let notObject = sut.asked("find", "[]", in: world)
        
        // Then
        #expect(missing == fixture.refusal([("/text", .missing)]))
        #expect(number == fixture.refusal([("/text", .form)]))
        #expect(notObject == fixture.refusal([("", .form)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
