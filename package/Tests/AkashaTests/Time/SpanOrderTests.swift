//
//  SpanOrderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Span Order Tests")
struct SpanOrderTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("spans are ordered on the days of one year, where aeons and years hold as many as an integer names")
    func ordersOnRepeatingGranule() throws {
        // Given
        let sut = SpanOrder(grid: CalendarGrid(calendar: try fixture.calendar(TimeFixture.vast), tick: 1))
        let monthAndDay = days([SpanKey(level: 3, count: 1), SpanKey(level: 4, count: 1)])
        
        // When
        let ordered = sut.isOrderedRange(from: days([SpanKey(level: 4, count: 29)]), to: monthAndDay)
        let passed = sut.isOrderedRange(from: monthAndDay, to: days([SpanKey(level: 4, count: 31)]))
        
        // Then
        #expect(ordered)
        #expect(!passed)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func days(_ keys: [SpanKey]) -> SpanMeasure {
        SpanMeasure(unit: .chain(level: 4), keys: keys)
    }
}
