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
    
    @Test("the classes part the granules, and within one no granule placed moves back", arguments: Self.moves)
    func partsGranulesIntoClasses(keys: [SpanKey], count: Int) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(Self.nested), tick: 1)
        
        for direction in [TimeDirection.after, .before] {
            let sut = SpanPlacement(grid: grid, keys: keys, direction: direction)
            
            // When
            let classes = try #require(sut.classes(at: 2))
            
            // Then
            #expect(classes.count == count)
            var places: [Int: BigInteger] = [:]
            var index: BigInteger = -400
            while index < 400 {
                let positions = grid.positions(ofIndex: index, level: 3)
                let parent = grid.index(of: Array(positions[0...2]))
                let holding = classes.indices.filter { classes[$0].first(from: parent) == parent }
                #expect(holding.count == 1)
                
                let place = grid.index(of: sut.placed(from: positions))
                if let last = places[holding[0]] {
                    #expect(last <= place)
                }
                places[holding[0]] = place
                index += 1
            }
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A year of four months of 6, 3, 5 and 3 days of 4 watches.
    private static let nested = #"""
        {"type": "calendar", "id": "c1", "units": [{"name": "year"}, {"name": "month", "per": 4},
         {"name": "day", "per": [6, 3, 5, 3]}, {"name": "watch", "per": 4}]}
        """#
    /// Keys down to the days, and the classes they part them into, after and before alike: a class for the days kept
    /// and one for each count of days past a month's last, a second month's key adding those past its own.
    private static let moves: [([SpanKey], Int)] = [
        ([SpanKey(level: 0, count: 1)], 1),
        ([SpanKey(level: 1, count: 1)], 4),
        ([SpanKey(level: 1, count: 1), SpanKey(level: 2, count: 2)], 4)
    ]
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
