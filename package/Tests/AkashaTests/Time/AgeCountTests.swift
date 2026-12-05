//
//  AgeCountTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The distances after a base at which an entity is an age.
@Suite("Age Count Tests")
struct AgeCountTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("an age lies from its count of lengths after the base up to one more, its count the age less the first")
    func distancesCountFromFirst() throws {
        // Given
        let sut = AgeCount(length: 10, first: 1, granularity: nil, calendarOrigin: 0)
        
        // When
        let first = try sut.distances(at: 1)
        let third = try sut.distances(at: 3)
        
        // Then
        #expect(first == 0..<10)
        #expect(third == 20..<30)
    }
    
    @Test("an age below the first has no distances")
    func ageBelowFirstHasNone() throws {
        // Given
        let sut = AgeCount(length: 10, first: 1, granularity: nil, calendarOrigin: 0)
        
        // When
        let below = try sut.distances(at: 0)
        
        // Then
        #expect(below == nil)
    }
    
    @Test("an age whose distances leave Int's range throws")
    func overflowThrows() {
        // Given
        let sut = AgeCount(length: Int.max, first: 0, granularity: nil, calendarOrigin: 0)
        
        // When
        let thrown = #expect(throws: TimeOverflow.self) {
            try sut.distances(at: 2)
        }
        
        // Then
        #expect(thrown != nil)
    }
    
    // MARK: - Public
    // MARK: - Private
}
