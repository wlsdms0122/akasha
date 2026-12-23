//
//  GranuleRunsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Granule Runs Tests")
struct GranuleRunsTests {
    // MARK: - Property
    /// The granules 2, 3, 4 and 7 of every ten.
    private static let sut = GranuleRuns(level: 2, period: 10, runs: [2...4, 7...7])
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the nearest granule either way is found across periods")
    func findsNearestGranules() {
        // Given
        let sut = Self.sut
        
        for index in -25...25 {
            // When
            let first = sut.first(from: BigInteger(index))
            let last = sut.last(through: BigInteger(index))
            
            // Then
            #expect(first == (index...).first(where: Self.holds).map { BigInteger($0) })
            #expect(last == (-60...index).last(where: Self.holds).map { BigInteger($0) })
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func holds(_ index: Int) -> Bool {
        [2, 3, 4, 7].contains(((index % 10) + 10) % 10)
    }
}
