//
//  GranuleStepTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Granule Step Tests")
struct GranuleStepTests {
    // MARK: - Property
    /// A day's start, a span's keys as level and count, its direction, and the start of the day it places.
    private static let placements: [(BigInteger, [[Int]], TimeDirection, BigInteger)] = [
        (720, [[1, 1]], .after, 744 + 27 * 24),
        (720, [[1, 1], [2, 3]], .after, 1416 + 2 * 24),
        (1416 + 30 * 24, [[1, 1]], .before, 744 + 27 * 24),
        (1416 + 30 * 24, [[0, 1]], .after, 2160 + 1416 + 30 * 24),
        (0, [[2, 1]], .before, -24),
        (48, [[2, 7]], .after, 216)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a span places key by key from its coarsest, a finer number clamped to its parent's", arguments: placements)
    func placesKeyByKey(start: BigInteger, keys: [[Int]], direction: TimeDirection, placed: BigInteger) throws {
        // Given
        let days = try granularity(level: 2)
        let spanKeys = keys.map { SpanKey(level: $0[0], count: BigInteger($0[1])) }
        let sut = GranuleStep.placement(days, keys: spanKeys, direction: direction)
        
        // When
        let result = sut.apply(start)
        
        // Then
        #expect(result == placed)
    }
    
    @Test("the next start follows a granule however long it is")
    func stepsToTheNextStart() throws {
        // Given
        let sut = GranuleStep.next(try granularity(level: 1))
        
        // When
        let afterFebruary = sut.apply(744)
        let afterMarch = sut.apply(1416)
        
        // Then
        #expect(afterFebruary == 1416)
        #expect(afterMarch == 2160)
    }
    
    @Test("a map in pieces is each piece's on the starts its source admits")
    func placesByPiece() throws {
        // Given
        let grid = try granularity(level: 3).grid
        let keys = [SpanKey(level: 1, count: 1), SpanKey(level: 3, count: 0)]
        let placement = SpanPlacement(grid: grid, keys: [keys[0]], direction: .after)
        let classes = try #require(placement.classes(at: 2))
        let sut = GranuleStep.pieces(classes.map { runs in
            let hours = Granularity(grid: grid, unit: .chain(level: 3), runs: runs)
            
            return .placement(hours, keys: keys, direction: .after)
        })
        
        // When
        let kept = sut.apply(27 * 24 + 10)
        let clamped = sut.apply(29 * 24 + 3)
        
        // Then
        #expect(classes.count == 4)
        #expect(kept == 1402)
        #expect(clamped == 1395)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func granularity(level: Int) throws -> Granularity {
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        
        return Granularity(grid: grid, unit: .chain(level: level))
    }
}
