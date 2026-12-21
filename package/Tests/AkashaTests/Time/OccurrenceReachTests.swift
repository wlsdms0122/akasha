//
//  OccurrenceReachTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Occurrence Reach Tests")
struct OccurrenceReachTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("windows meet or are empty as on every granule of the last two units", arguments: OccurrenceReachTests.nested)
    func holdsAsOnEveryGranule(calendar text: String) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
        var state: UInt64 = 31
        var outcomes: [Bool] = []
        
        for trial in 0..<80 {
            let level = grid.levelCount - 1 - trial % 2
            let granularity = Granularity(grid: grid, unit: .chain(level: level))
            let granules = everyGranule(of: grid, at: level)
            let least = measure(at: level, &state)
            let most = measure(at: level, &state)
            let isWidening = random(&state, below: 2) == 0
            let sut = OccurrenceReach(least: least, most: most, isWidening: isWidening)
            
            for occurrence in (0..<4).map({ BigInteger($0) }) {
                // When
                let holds = sut.holds(at: occurrence, in: granularity)
                
                // Then
                let expected = holdsOnEvery(
                    granules,
                    least: least,
                    most: most,
                    times: occurrence,
                    isWidening: isWidening,
                    in: granularity
                )
                #expect(holds == expected)
                outcomes.append(holds)
            }
        }
        #expect(outcomes.contains(true) && outcomes.contains(false))
    }
    
    @Test("windows meet or are empty as from every start of a cycle", arguments: OccurrenceReachTests.nested)
    func holdsAsFromEveryStart(calendar text: String) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
        var state: UInt64 = 47
        var outcomes: [Bool] = []
        
        for trial in 0..<60 {
            let level = grid.levelCount - 1 - trial % 2
            let per = BigInteger([2, 3, 5, 7][random(&state, below: 4)])
            let start = BigInteger(random(&state, below: 20))
            let granularity = Granularity(grid: grid, unit: .cycle(level: level, per: per, startIndex: start))
            let granules = everyStart(of: granularity)
            let least = measure(at: level, &state)
            let most = measure(at: level, &state)
            let isWidening = random(&state, below: 2) == 0
            let sut = OccurrenceReach(least: least, most: most, isWidening: isWidening)
            
            for occurrence in (0..<4).map({ BigInteger($0) }) {
                // When
                let holds = sut.holds(at: occurrence, in: granularity)
                
                // Then
                let expected = holdsOnEvery(
                    granules,
                    least: least,
                    most: most,
                    times: occurrence,
                    isWidening: isWidening,
                    in: granularity
                )
                #expect(holds == expected)
                outcomes.append(holds)
            }
        }
        #expect(outcomes.contains(true) && outcomes.contains(false))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Calendars below whose repeating unit numbers take few values or run long.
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
    
    private func measure(at level: Int, _ state: inout UInt64) -> SpanMeasure {
        var keys: [SpanKey] = []
        for current in 1...level where current == level || random(&state, below: 2) == 0 {
            keys.append(SpanKey(level: current, count: BigInteger(random(&state, below: 20))))
        }
        
        return SpanMeasure(unit: .chain(level: level), keys: keys)
    }
    
    /// The positions of every granule of `level` in the first granule of the repeating unit, its numbers below the
    /// coarsest from which every unit down has an integer `per` at 0.
    private func everyGranule(of grid: CalendarGrid, at level: Int) -> [[BigInteger]] {
        var fixed = level
        while fixed > 0, case .constant? = grid.calendar.units[fixed].per {
            fixed -= 1
        }
        let count = grid.descendants(of: grid.repeatingLevel(through: fixed), at: 0, to: fixed)
        var granules: [[BigInteger]] = []
        var index: BigInteger = 0
        while index < count {
            granules.append(grid.positions(ofIndex: index, level: fixed) + Array(repeating: 0, count: level - fixed))
            index += 1
        }
        
        return granules
    }
    
    /// The positions of every start of a cycle within the common length of its period and a granule of the repeating
    /// unit, from which on its starts and the granules of every unit repeat.
    private func everyStart(of granularity: Granularity) -> [[BigInteger]] {
        let grid = granularity.grid
        let level = granularity.unit.level
        let repeating = grid.instant(grid.lengths[grid.repeatingLevel(through: level)][0])
        let length = Periodicity(count: 1, length: repeating).common(with: granularity).length
        var starts: [[BigInteger]] = []
        var start = granularity.ceil(0)
        while let current = start, current < length {
            starts.append(grid.positions(holding: grid.own(current), level: level))
            start = granularity.next(current)
        }
        
        return starts
    }
    
    /// Whether from each of `granules` the window of the occurrence `occurrence` meets the next one's where
    /// `isWidening`, and is empty where not.
    private func holdsOnEvery(
        _ granules: [[BigInteger]],
        least: SpanMeasure,
        most: SpanMeasure,
        times occurrence: BigInteger,
        isWidening: Bool,
        in granularity: Granularity
    ) -> Bool {
        let grid = granularity.grid
        let near = SpanPlacement(grid: grid, keys: least.multiplied(by: occurrence).keys, direction: .after)
        let far = SpanPlacement(grid: grid, keys: most.multiplied(by: occurrence).keys, direction: .after)
        let next = SpanPlacement(grid: grid, keys: least.multiplied(by: occurrence + 1).keys, direction: .after)
        
        return granules.allSatisfy { positions in
            let nearStart = grid.instant(grid.start(of: near.placed(from: positions)))
            let farStart = grid.instant(grid.start(of: far.placed(from: positions)))
            guard isWidening else { return nearStart > farStart }
            
            let nextStart = grid.instant(grid.start(of: next.placed(from: positions)))
            guard let following = granularity.next(farStart) else { return false }
            
            return nearStart <= farStart && nextStart <= following
        }
    }
    
    private func random(_ state: inout UInt64, below bound: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        
        return Int((state >> 33) % UInt64(bound))
    }
}
