//
//  SpanPlacementTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Span Placement Tests")
struct SpanPlacementTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the next placement places the granule after the one placed", arguments: SpanPlacementTests.keys)
    func placesTheNextGranule(keys: [SpanKey]) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(Self.calendar), tick: 1)
        
        for direction in [TimeDirection.after, .before] {
            let placement = SpanPlacement(grid: grid, keys: keys, direction: direction)
            let sut = placement.next(at: 3)
            
            var index: BigInteger = 200
            while index < 600 {
                let positions = grid.positions(ofIndex: index, level: 3)
                index += 1
                
                // When
                let placed = sut.placed(from: positions)
                
                // Then
                #expect(grid.index(of: placed) == grid.index(of: placement.placed(from: positions)) + 1)
            }
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// An aeon of three years of 12, 30 and 5 months of 4 days.
    private static let calendar = #"""
        {"type": "calendar", "id": "c1", "units": [{"name": "aeon"}, {"name": "year", "per": 3},
         {"name": "month", "per": [12, 30, 5]}, {"name": "day", "per": 4}]}
        """#
    private static let keys = [
        [SpanKey(level: 1, count: 1)],
        [SpanKey(level: 2, count: 7), SpanKey(level: 3, count: 2)],
        [SpanKey(level: 3, count: 0)]
    ]
}
