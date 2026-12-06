//
//  UngivenTests.swift
//  FixtureTests
//

import Testing

struct UngivenTests {
    // MARK: - Property
    private let sut = 1
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a test without its Given")
    func startsAtWhen() {
        // When
        let result = sut + 1
        
        // Then
        #expect(result == 2)
    }
    
    // MARK: - Public
    // MARK: - Private
}
