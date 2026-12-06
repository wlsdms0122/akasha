//
//  PeriodicityTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How the granules a span places repeat, checked against the placement the time phase uses.
@Suite("Periodicity Tests")
struct PeriodicityTests {
    // MARK: - Property
    /// A calendar whose last unit lasts 30 hours of `cal`: a season of two moons of 10 and 11 sols, 630 hours.
    private static let lunar = #"""
        {"type": "calendar", "id": "lunar",
         "units": [{"name": "season"}, {"name": "moon", "per": 2}, {"name": "sol", "per": [10, 11]}],
         "base": {"calendar": "cal", "unit": "hour", "count": 30}, "start": {"year": 1, "month": 1, "day": 1}}
        """#
    
    /// A calendar, a span of it, and how many times more it is taken to place a granule how many hours later.
    private static let periods: [(String, String, Int, Int)] = [
        ("cal", #"{"year": 1}"#, 1, 2160),
        ("cal", #"{"month": 1}"#, 3, 2160),
        ("cal", #"{"day": 7}"#, 1, 7 * 24),
        ("cal", #"{"week": 1, "day": 0}"#, 1, 7 * 24),
        ("cal", #"{"month": 1, "day": 3}"#, 3, 2160 + 9 * 24),
        ("lunar", #"{"calendar": "lunar", "moon": 1}"#, 2, 21 * 30)
    ]
    
    /// A span of `cal`, a granularity a window reads, and the periodicity both repeat with.
    private static let commons: [(String, String, String, Int, Int)] = [
        (#"{"day": 1}"#, "cal", "week", 7, 7 * 24),
        (#"{"day": 1}"#, "cal", "month", 90, 2160),
        (#"{"day": 7}"#, "lunar", "season", 15, 15 * 7 * 24)
    ]
    
    /// Instants in and around year 1 of `cal`, from which the granules placed after are those holding them.
    private static let instants = [0, 30 * 24 + 5, 744 + 27 * 24 + 12, 1416 + 30 * 24 + 23, -24, 3 * 2160 + 800]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a span repeats after one time where its units' granules are alike, else after its units' periods",
        arguments: periods)
    func findsPeriodicity(calendar: String, span: String, count: Int, length: Int) throws {
        // Given
        let grid = try grid(calendar)
        let measure = try measure(span, in: grid)
        
        // When
        let sut = try Periodicity(measure, in: grid)
        
        // Then
        #expect(sut == Periodicity(count: count, length: length))
    }
    
    @Test("taken its count more times, a span places the granule its length later, and no fewer times do so",
        arguments: periods)
    func repeatsInPlacement(calendar: String, span: String, count: Int, length: Int) throws {
        // Given
        let grid = try grid(calendar)
        let measure = try measure(span, in: grid)
        let sut = try Periodicity(measure, in: grid)
        
        // When
        let shifts = try shifts(measure, in: grid, by: sut.count)
        let fewer = try (1..<sut.count).map { times in Set(try self.shifts(measure, in: grid, by: times)) }
        
        // Then
        #expect(Set(shifts) == [sut.length])
        #expect(fewer.allSatisfy { $0.count > 1 })
    }
    
    @Test("placed after a granule of a finer unit, with 0 for each unit after its finest, a span repeats alike",
        arguments: [#"{"month": 1}"#, #"{"week": 1, "day": 0}"#])
    func repeatsFromFinerUnit(span: String) throws {
        // Given
        let grid = try grid("cal")
        let measure = try measure(span, in: grid)
        let hours = SpanMeasure(unit: .chain(level: 3), keys: measure.keys + [SpanKey(level: 3, count: 0)])
        
        // When
        let sut = try Periodicity(hours, in: grid)
        let shifts = try shifts(hours, in: grid, by: sut.count)
        let fromSpanUnit = try Periodicity(measure, in: grid)
        
        // Then
        #expect(sut == fromSpanUnit)
        #expect(Set(shifts) == [sut.length])
    }
    
    @Test("a common periodicity moves the starts of the granularity a window reads onto its starts",
        arguments: commons)
    func repeatsWithGranularity(span: String, calendar: String, unit: String, count: Int, length: Int) throws {
        // Given
        let grid = try grid("cal")
        let measure = try measure(span, in: grid)
        let other = try self.grid(calendar)
        let granularity = Granularity(grid: other, unit: try other.unit(named: unit))
        
        // When
        let sut = try Periodicity(measure, in: grid).common(with: granularity)
        let starts = try Self.instants.map { instant in try #require(try granularity.floor(instant)) }
        let moved = try starts.map { start in try #require(try granularity.ceil(start + sut.length)) }
        
        // Then
        #expect(sut == Periodicity(count: count, length: length))
        #expect(moved == starts.map { $0 + sut.length })
        #expect(Set(try shifts(measure, in: grid, by: sut.count)) == [sut.length])
    }
    
    @Test("a range's two spans matched to each other repeat after one count, each by its own length")
    func matchesRange() throws {
        // Given
        let grid = try grid("cal")
        let least = try Periodicity(try measure(#"{"day": 1}"#, in: grid), in: grid)
        let sut = try Periodicity(try measure(#"{"month": 1}"#, in: grid), in: grid)
        
        // When
        let most = try sut.matched(to: least)
        let matchedLeast = try least.matched(to: sut)
        
        // Then
        #expect(most == Periodicity(count: 3, length: 2160))
        #expect(matchedLeast == Periodicity(count: 3, length: 3 * 24))
    }
    
    @Test("a span times a number has each of its numbers times it")
    func multipliesSpan() throws {
        // Given
        let sut = try measure(#"{"week": 2, "day": 3}"#, in: try grid("cal"))
        
        // When
        let tripled = try sut.multiplied(by: 3)
        
        // Then
        #expect(tripled.unit == sut.unit)
        #expect(tripled.keys == [SpanKey(level: 2, count: 42), SpanKey(level: 2, count: 9)])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// `cal` in hours, or `lunar` in its 30 hours to a sol.
    private func grid(_ id: String) throws -> CalendarGrid {
        let canon = try fixture.canon([TimeFixture.calendar, Self.lunar])
        guard
            let calendar = canon.record(id)?.calendar,
            let grid = CalendarGrid(calendar: calendar, tick: id == "cal" ? 1 : 30)
        else {
            throw TimeOverflow()
        }
        
        return grid
    }
    
    private func measure(_ text: String, in grid: CalendarGrid) throws -> SpanMeasure {
        let field = Field(value: .object(try fixture.object(text)), pointer: JSONPointer())
        guard let span = Span(field, reader: FormReader()) else { throw TimeOverflow() }
        
        return try SpanMeasure(span, in: grid, isOrdinal: false)
    }
    
    /// How far the granule the span places after each granule holding an instant moves when it is taken `times` more,
    /// from 0 to 7 times.
    private func shifts(_ measure: SpanMeasure, in grid: CalendarGrid, by times: Int) throws -> [Int] {
        let granularity = Granularity(grid: grid, unit: measure.unit)
        var shifts: [Int] = []
        for instant in Self.instants {
            let start = try #require(try granularity.floor(instant))
            for taken in 0..<8 {
                let near = try placed(measure, times: taken, after: start, in: granularity)
                let far = try placed(measure, times: taken + times, after: start, in: granularity)
                shifts.append(far - near)
            }
        }
        
        return shifts
    }
    
    private func placed(
        _ measure: SpanMeasure,
        times: Int,
        after start: Int,
        in granularity: Granularity
    ) throws -> Int {
        let step = GranuleStep.placement(granularity, keys: try measure.multiplied(by: times).keys, direction: .after)
        
        return try #require(try step.apply(start))
    }
}
