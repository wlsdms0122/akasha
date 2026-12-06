//
//  CheckerTests.swift
//  FixtureTests
//

import Testing

struct CheckerTests {
    // MARK: - Property
    private let sut = 1
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a checker counts", arguments: [1, 2])
    func counts(number: Int) {
        // Given
        let other = number
        
        // When
        let result = sut + other
        
        // Then
        #expect(result > 1)
    }
    
    // MARK: - Public
    // MARK: - Private
}
