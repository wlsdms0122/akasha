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
    private static let placements: [(Int, [[Int]], TimeDirection, Int)] = [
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
    func placesKeyByKey(start: Int, keys: [[Int]], direction: TimeDirection, placed: Int) throws {
        // Given
        let days = try granularity(level: 2)
        let spanKeys = keys.map { SpanKey(level: $0[0], count: $0[1]) }
        let sut = GranuleStep.placement(days, keys: spanKeys, direction: direction)
        
        // When
        let result = try sut.apply(start)
        
        // Then
        #expect(result == placed)
    }
    
    @Test("the next start follows a granule however long it is")
    func stepsToTheNextStart() throws {
        // Given
        let sut = GranuleStep.next(try granularity(level: 1))
        
        // When
        let afterFebruary = try sut.apply(744)
        let afterMarch = try sut.apply(1416)
        
        // Then
        #expect(afterFebruary == 1416)
        #expect(afterMarch == 2160)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func granularity(level: Int) throws -> Granularity {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        
        return Granularity(grid: grid, unit: .chain(level: level))
    }
}
