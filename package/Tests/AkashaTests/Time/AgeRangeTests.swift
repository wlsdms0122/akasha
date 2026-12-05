//
//  AgeRangeTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Ages read from personal time and the distance after the base ages are counted from.
@Suite("Age Range Tests")
struct AgeRangeTests {
    // MARK: - Property
    private static let count = AgeCount(length: 10, first: 1, granularity: nil, calendarOrigin: 0)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("ages are the first age and the whole lengths after the base, the most one less at a strict bound")
    func agesCountWholeLengthsFromFirst() {
        // Given
        let personalTime = DistanceRange(least: Bound(3), most: Bound(17))
        let counted = DistanceRange(least: Bound(8), most: Bound(20, isStrict: true))
        
        // When
        let sut = AgeRange(personalTime: personalTime, counted: counted, count: Self.count)
        
        // Then
        #expect(sut == AgeRange(least: 1, most: 2))
    }
    
    @Test("a base below 0 in some history counts from the first age, as personal time below 0 has none")
    func countedBelowZeroIsFirst() {
        // Given
        let personalTime = DistanceRange(least: Bound(-5), most: Bound(25))
        let counted = DistanceRange(least: Bound(-2), most: Bound(28))
        
        // When
        let sut = AgeRange(personalTime: personalTime, counted: counted, count: Self.count)
        
        // Then
        #expect(sut == AgeRange(least: 1, most: 3))
    }
    
    @Test("a point whose personal time is below 0 in every history has no age, though its base lies before it")
    func personalTimeBelowZeroHasNone() {
        // Given
        let personalTime = DistanceRange(least: Bound(-5), most: Bound(0, isStrict: true))
        let counted = DistanceRange(least: Bound(2), most: Bound(6))
        
        // When
        let sut = AgeRange(personalTime: personalTime, counted: counted, count: Self.count)
        
        // Then
        #expect(sut == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
}
