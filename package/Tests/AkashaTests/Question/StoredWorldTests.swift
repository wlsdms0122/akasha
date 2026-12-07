//
//  StoredWorldTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Stored World Tests")
struct StoredWorldTests {
    // MARK: - Property
    /// The fixture's world with a statement that Mara dies before she is born, so its records allow no history.
    private static let conflicting = QuestionFixture.world + [
        #"{"type": "statement", "id": "st_late", "holds": {"precedes": {"a": "ev_death", "b": "ev_birth"}}}"#
    ]
    
    private let fixture = QuestionFixture()
    private let time = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a question that reads only records is answered without finding the histories")
    func answersFromRecords() throws {
        // Given
        let sut = QuestionAsker(world: WorldHistory(canon: try time.canon(Self.conflicting)))
        
        // When
        let answer = try sut.asked("record", input: Array(#"{"id": "mara"}"#.utf8))
        
        // Then
        #expect(answer.readsHistories == false)
    }
    
    @Test("a question that reads the histories of records that allow none refuses with the time phase's refusal")
    func refusesWithTimePhase() throws {
        // Given
        let sut = QuestionAsker(world: WorldHistory(canon: try time.canon(Self.conflicting)))
        
        // When
        let ask = { try sut.answer("age", input: Array(#"{"entity": "mara", "at": "ev_feast"}"#.utf8)) }
        
        // Then
        #expect(throws: PhaseRefusal<TimeReason>.self) { try ask() }
    }
    
    @Test("a question that reads the histories finds them, answering as over a world held to the phases")
    func findsHistories() throws {
        // Given
        let input = Array(#"{"entity": "mara", "at": "ev_feast"}"#.utf8)
        let held = try QuestionAsker(world: try fixture.world()).answer("age", input: input)
        let sut = QuestionAsker(world: WorldHistory(canon: try time.canon(QuestionFixture.world)))
        
        // When
        let answer = try sut.answer("age", input: input)
        
        // Then
        #expect(answer == held)
    }
    
    // MARK: - Public
    // MARK: - Private
}
