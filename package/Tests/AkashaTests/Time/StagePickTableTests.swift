//
//  StagePickTableTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The pick node of each reference, one for every reading of it.
@Suite("Stage Pick Table Tests")
struct StagePickTableTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reference read twice reads one node, and another reference of the event another")
    func givesOneNodePerReference() {
        // Given
        let sut = StagePickTable(table: PointTable())
        let effect = JSONPointer().appending("effects").appending(0)
        let participant = JSONPointer().appending("participants").appending(0)
        
        // When
        let first = sut.node(at: "ev_cut", field: effect)
        let again = sut.node(at: "ev_cut", field: effect)
        let other = sut.node(at: "ev_cut", field: participant)
        let elsewhere = sut.node(at: "ev_heal", field: effect)
        
        // Then
        #expect(first == again)
        #expect(Set([first, other, elsewhere]).count == 3)
    }
    
    // MARK: - Public
    // MARK: - Private
}
