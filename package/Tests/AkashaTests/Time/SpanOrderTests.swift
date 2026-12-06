//
//  SpanOrderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Span Order Tests")
struct SpanOrderTests {
    // MARK: - Property
    /// Two spans of `TimeFixture.calendar`, whose months last 31, 28 and 31 days, and whether they make an ordered
    /// range.
    private static let pairs: [(String, String, Bool)] = [
        (#"{"day": 1}"#, #"{"day": 2}"#, true),
        (#"{"day": 2}"#, #"{"day": 1}"#, false),
        // Two months are at least 59 days from any day, after and before.
        (#"{"day": 40}"#, #"{"month": 2, "day": 0}"#, true),
        // From January 1 both place March 1, and from March 15 the 59 days place a nearer day.
        (#"{"day": 59}"#, #"{"month": 2, "day": 0}"#, true),
        // From January 1 a month and 30 days places March 3, two months March 1.
        (#"{"month": 1, "day": 30}"#, #"{"month": 2, "day": 0}"#, false),
        (#"{"month": 1, "day": 3}"#, #"{"month": 2}"#, false),
        // A month is at most 31 days, which it is from a day of March, and fewer from a day of February.
        (#"{"month": 1, "hour": 0}"#, #"{"day": 31, "hour": 0}"#, true),
        (#"{"month": 1, "hour": 0}"#, #"{"day": 30, "hour": 0}"#, false),
        (#"{"week": 1, "day": 3}"#, #"{"day": 11}"#, true),
        // A week is seven days from every day.
        (#"{"week": 1, "day": 0}"#, #"{"day": 7}"#, false),
        (#"{"week": 2}"#, #"{"week": 1}"#, false),
        (#"{"year": 10000000}"#, #"{"year": 100000000}"#, true)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two spans make a range where the first places no farther from every granule and nearer from some",
          arguments: pairs)
    func ordersSpansFromEveryGranule(least: String, most: String, isOrdered: Bool) throws {
        // Given
        let grid = try grid()
        let sut = SpanOrder(grid: grid)
        let near = try SpanMeasure(try span(least), in: grid, isOrdinal: false)
        let far = try SpanMeasure(try span(most), in: grid, isOrdinal: false)
        
        // When
        let result = try sut.isOrderedRange(from: near, to: far)
        
        // Then
        #expect(result == isOrdered)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func grid() throws -> CalendarGrid {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        
        return grid
    }
    
    private func span(_ text: String) throws -> Span {
        let field = Field(value: .object(try fixture.object(text)), pointer: JSONPointer())
        guard let span = Span(field, reader: FormReader()) else { throw TimeOverflow() }
        
        return span
    }
}
