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
    
    @Test("spans are ordered as on every granule of one repeating granule", arguments: SpanOrderTests.nested)
    func ordersAsEveryGranule(calendar text: String) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
        let sut = SpanOrder(grid: grid)
        let level = grid.levelCount - 1
        var state: UInt64 = 7
        var outcomes: [Bool] = []
        
        for _ in 0..<200 {
            let least = span(at: level, &state)
            let most = span(at: level, &state)
            
            // When
            let ordered = sut.isOrderedRange(from: least, to: most)
            
            // Then
            #expect(ordered == isOrderedOnEveryGranule(from: least, to: most, in: grid))
            outcomes.append(ordered)
        }
        #expect(outcomes.contains(true) && outcomes.contains(false))
    }
    
    @Test("spans are ordered over a year of 10^15 months by its few stretches")
    func ordersOverManyMonths() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(Self.manyMonths), tick: 1)
        let sut = SpanOrder(grid: grid)
        let twelveMonths = SpanMeasure(unit: .chain(level: 3), keys: [SpanKey(level: 2, count: 12)])
        let year = SpanMeasure(unit: .chain(level: 3), keys: [SpanKey(level: 1, count: 1)])
        let month = SpanMeasure(unit: .chain(level: 3), keys: [SpanKey(level: 2, count: 1)])
        let thirtyDays = SpanMeasure(unit: .chain(level: 3), keys: [SpanKey(level: 3, count: 30)])
        
        // When
        let ordered = sut.isOrderedRange(from: twelveMonths, to: year)
        let reversed = sut.isOrderedRange(from: year, to: twelveMonths)
        let equal = sut.isOrderedRange(from: thirtyDays, to: month)
        
        // Then
        #expect(ordered)
        #expect(!reversed)
        #expect(!equal)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Calendars below whose repeating unit numbers take few values or run long: months and hours of two counts,
    /// weeks of a constant count between them.
    private static let nested = [
        #"""
        {"type": "calendar", "id": "c1", "units": [{"name": "aeon"}, {"name": "year", "per": 3},
         {"name": "month", "per": [12, 30, 5]}, {"name": "day", "per": 4}]}
        """#,
        #"""
        {"type": "calendar", "id": "c2", "units": [{"name": "aeon"}, {"name": "year", "per": 2},
         {"name": "month", "per": [7, 3]}, {"name": "day", "per": 2}, {"name": "hour", "per": [5, 9]}]}
        """#,
        #"""
        {"type": "calendar", "id": "c3", "units": [{"name": "aeon"}, {"name": "year", "per": 2},
         {"name": "month", "per": [6, 2]}, {"name": "week", "per": 5}, {"name": "day", "per": 3},
         {"name": "hour", "per": [4, 7, 2]}]}
        """#
    ]
    /// Three years to an aeon, of 12, 10^15 and 12 months of 30 days.
    private static let manyMonths = #"""
        {"type": "calendar", "id": "many", "units": [{"name": "aeon"}, {"name": "year", "per": 3},
         {"name": "month", "per": [12, 1000000000000000, 12]}, {"name": "day", "per": 30}]}
        """#
    
    private func days(_ keys: [SpanKey]) -> SpanMeasure {
        SpanMeasure(unit: .chain(level: 4), keys: keys)
    }
    
    /// A span with a key at `level` and at some coarser levels, each counting past the most a parent of `nested`
    /// holds.
    private func span(at level: Int, _ state: inout UInt64) -> SpanMeasure {
        var keys: [SpanKey] = []
        for current in 0...level where current == level || random(&state, below: 3) == 0 {
            keys.append(SpanKey(level: current, count: BigInteger(random(&state, below: current == 0 ? 3 : 80))))
        }
        
        return SpanMeasure(unit: .chain(level: level), keys: keys)
    }
    
    /// The order read from every granule of the coarsest unit from which every unit down has an integer `per`, in
    /// one granule of the repeating unit.
    private func isOrderedOnEveryGranule(from least: SpanMeasure, to most: SpanMeasure, in grid: CalendarGrid) -> Bool {
        let level = least.unit.level
        var fixed = level
        while fixed > 0, case .constant? = grid.calendar.units[fixed].per {
            fixed -= 1
        }
        let count = grid.descendants(of: grid.repeatingLevel(through: fixed), at: 0, to: fixed)
        var differs = false
        var index: BigInteger = 0
        while index < count {
            let positions = grid.positions(ofIndex: index, level: fixed) + Array(repeating: 0, count: level - fixed)
            index += 1
            for direction in [TimeDirection.after, .before] {
                let near = grid.start(of: SpanPlacement(grid: grid, keys: least.keys, direction: direction)
                    .placed(from: positions))
                let far = grid.start(of: SpanPlacement(grid: grid, keys: most.keys, direction: direction)
                    .placed(from: positions))
                guard direction == .after ? near <= far : near >= far else { return false }
                
                differs = differs || near != far
            }
        }
        
        return differs
    }
    
    private func random(_ state: inout UInt64, below bound: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        
        return Int((state >> 33) % UInt64(bound))
    }
}
