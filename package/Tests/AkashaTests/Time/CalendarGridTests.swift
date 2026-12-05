//
//  CalendarGridTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Calendar Grid Tests")
struct CalendarGridTests {
    // MARK: - Property
    /// Each date of `cal` to every unit, and the hour of world time it starts at.
    private static let starts: [([Int], Int)] = [
        ([1, 1, 1, 0], 0),
        ([1, 2, 28, 0], 744 + 27 * 24),
        ([1, 3, 1, 5], 1416 + 5),
        ([2, 3, 31, 23], 2160 + 1416 + 30 * 24 + 23),
        ([0, 3, 31, 0], -24),
        ([-1, 1, 1, 0], -2 * 2160)
    ]
    
    /// The largest integers a JSON value holds (AKASHA-1), whose years leave `Int`'s range in hours.
    private static let largest = [9_007_199_254_740_991, -9_007_199_254_740_991]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a date names the granule starting where its parents' granules before it end", arguments: starts)
    func placesDates(numbers: [Int], start: Int) throws {
        // Given
        let sut = try grid()
        let date = fixture.date(numbers[0], numbers[1], numbers[2], numbers[3])
        
        // When
        let positions = try sut.positions(of: try fixture.calendarDate(date))
        let placed = try sut.start(of: positions.compactMap { $0 })
        let written = try sut.date(holding: start)
        
        // Then
        #expect(placed == start)
        #expect(written == date)
    }
    
    @Test("a granule's length follows its number inside its parent, and a parent's is its children's together")
    func measuresGranules() throws {
        // Given
        let sut = try grid()
        
        // When
        let months = (0..<3).map { sut.length(1, at: $0) }
        let year = sut.length(0, at: 0)
        let daysInYear = try sut.descendants(of: 0, at: 0, to: 2)
        
        // Then
        #expect(months == [744, 672, 744])
        #expect(year == 2160)
        #expect(daysInYear == 90)
    }
    
    @Test("granules are counted in order across their parents, before the first as well")
    func countsGranules() throws {
        // Given
        let sut = try grid()
        
        // When
        let index = try sut.index(of: [1, 2, 0])
        let positions = try sut.positions(ofIndex: index, level: 2)
        let before = try sut.positions(ofIndex: -1, level: 2)
        let holding = try sut.positions(holding: -1, level: 3)
        
        // Then
        #expect(index == 90 + 59)
        #expect(positions == [1, 2, 0])
        #expect(before == [-1, 2, 30])
        #expect(holding == [-1, 2, 30, 23])
    }
    
    @Test("a date with an era counts its first unit from the era's first granule, as 0 for its number 1")
    func countsEraDates() throws {
        // Given
        let sut = try grid()
        let date = try fixture.object(#"{"era": "new", "year": 2, "month": 3}"#)
        
        // When
        let positions = try sut.positions(of: try fixture.calendarDate(date))
        
        // Then
        #expect(positions == [1, 2, nil, nil])
    }
    
    @Test("a number whose granule leaves Int's range throws instead of trapping", arguments: largest)
    func throwsPastIntsRange(year: Int) throws {
        // Given
        let sut = try grid()
        let date = try fixture.object(#"{"year": \#(year)}"#)
        
        // When
        let placing = { try sut.start(of: try sut.positions(of: try fixture.calendarDate(date)).compactMap { $0 }) }
        
        // Then
        #expect(throws: TimeOverflow.self) { try placing() }
    }
    
    // MARK: - Public
    // MARK: - Private
    private func grid() throws -> CalendarGrid {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        
        return grid
    }
}
