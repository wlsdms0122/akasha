//
//  CellIntervalTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Cell Interval Tests")
struct CellIntervalTests {
    // MARK: - Property
    private static let ranges = [
        DistanceRange(least: Bound(-3), most: Bound(2)),
        DistanceRange(least: Bound(-3, isStrict: true), most: Bound(-2, isStrict: true)),
        DistanceRange(least: Bound(4), most: Bound(4)),
        DistanceRange(least: nil, most: Bound(-1, isStrict: true)),
        DistanceRange(least: Bound(0, isStrict: true), most: nil)
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a range of whole ends is the cells it holds, which write it back", arguments: ranges)
    func writesRange(range: DistanceRange) throws {
        // Given
        let sut = try #require(CellInterval(range))
        
        // When
        let written = sut.range
        
        // Then
        #expect(written == range)
    }
    
    @Test("no instant lies strictly after an instant and up to it, so it is no interval")
    func refusesEmpty() {
        // Given
        let range = DistanceRange(least: Bound(4, isStrict: true), most: Bound(4))
        
        // When
        let sut = CellInterval(range)
        
        // Then
        #expect(sut == nil)
    }
    
    @Test("a range of the reals holds each instant of the cells within it and only instants of those that cover it",
          arguments: [
            (quarters(10), quarters(16), CellInterval(least: 6, most: 8), (5, 8)),
            (quarters(8, delta: 1), quarters(16, delta: -1), CellInterval(least: 5, most: 7), (5, 7)),
            (quarters(9), quarters(11), nil, (5, 5))
          ] as [(DeltaRational, DeltaRational, CellInterval?, (BigInteger, BigInteger))])
    func keepsInside(
        least: DeltaRational,
        most: DeltaRational,
        within: CellInterval?,
        covering: (BigInteger, BigInteger)
    ) {
        // Given
        let range = RealRange(least: least, most: most)
        
        // When
        let sut = CellInterval(within: range)
        
        // Then
        #expect(sut == within)
        #expect(CellInterval(covering: range) == CellInterval(least: covering.0, most: covering.1))
    }
    
    @Test("its halves hold each of its cells once, down to one cell, which has none")
    func halvesToCells() {
        // Given
        let sut = CellInterval(least: -5, most: 3)
        
        // When
        var intervals = [sut]
        while intervals.contains(where: { $0.halves != nil }) {
            intervals = intervals.flatMap { $0.halves ?? [$0] }
        }
        
        // Then
        #expect(intervals == (-5...3).map { CellInterval(least: BigInteger($0), most: BigInteger($0)) })
    }
    
    // MARK: - Public
    // MARK: - Private
    /// `count` quarters, and `delta` times an infinitesimal.
    private static func quarters(_ count: BigInteger, delta: Int = 0) -> DeltaRational {
        DeltaRational(Rational(numerator: count, denominator: 4), delta: Rational(delta))
    }
}
