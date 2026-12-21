//
//  PlacementCellsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Placement Cells Tests")
struct PlacementCellsTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a placement moves starts affinely between neighbouring vertices", arguments: PlacementCellsTests.nested)
    func placesAffinelyOnCells(calendar text: String) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
        let level = grid.levelCount - 1
        var state: UInt64 = 11
        
        for _ in 0..<100 {
            let placement = placement(at: level, in: grid, &state)
            let sut = PlacementCells(grid: grid, unit: .chain(level: level), placements: [placement])
            
            // When
            let vertices = sut.vertices()
            
            // Then
            for run in runs(of: grid, at: level) {
                for (from, to) in edges(of: vertices, along: run) {
                    #expect(isAffine(placement, from: from, to: to, along: run, in: grid))
                }
            }
        }
    }
    
    @Test("placed starts differ least and most at vertices", arguments: PlacementCellsTests.nested)
    func boundsDifferencesAtVertices(calendar text: String) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
        let level = grid.levelCount - 1
        let granules = everyGranule(of: grid, at: level)
        var state: UInt64 = 23
        
        for _ in 0..<100 {
            let near = placement(at: level, in: grid, &state)
            let far = placement(at: level, in: grid, &state)
            let pairs = [(near, far), (near.next(at: level), far), (near, far.next(at: level))]
            let placements = [near, far, near.next(at: level), far.next(at: level)]
            let sut = PlacementCells(grid: grid, unit: .chain(level: level), placements: placements)
            
            // When
            let vertices = sut.vertices()
            
            // Then
            for (first, second) in pairs {
                let atVertices = differences(first, second, over: vertices, in: grid)
                let atEveryGranule = differences(first, second, over: granules, in: grid)
                #expect(atVertices.least == atEveryGranule.least && atVertices.most == atEveryGranule.most)
            }
        }
    }
    
    @Test("a cycle's vertices bound how far placed granules lie from its starts", arguments: PlacementCellsTests.nested)
    func boundsCycleDifferencesAtVertices(calendar text: String) throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
        var state: UInt64 = 41
        
        for trial in 0..<80 {
            let level = grid.levelCount - 1 - trial % 2
            let per = BigInteger([2, 3, 5, 7][random(&state, below: 4)])
            let start = BigInteger(random(&state, below: 20))
            let unit = GridUnit.cycle(level: level, per: per, startIndex: start)
            let granularity = Granularity(grid: grid, unit: unit)
            let starts = everyStart(of: granularity)
            let near = placement(at: level, in: grid, &state)
            let far = placement(at: level, in: grid, &state)
            let sut = PlacementCells(grid: grid, unit: unit, placements: [near, far])
            
            // When
            let vertices = sut.vertices()
            
            // Then
            let atVertices = differences(near, far, from: vertices, in: granularity)
            let atEveryStart = differences(near, far, from: starts, in: granularity)
            #expect(atVertices.map { [$0.min(), $0.max()] } == atEveryStart.map { [$0.min(), $0.max()] })
        }
    }
    
    @Test("a year of 10^15 months has vertices where a year and five months on clamps or crosses")
    func countsFewVertices() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(Self.manyMonths), tick: 1)
        let keys = [SpanKey(level: 1, count: 1), SpanKey(level: 2, count: 5)]
        let placement = SpanPlacement(grid: grid, keys: keys, direction: .after)
        let sut = PlacementCells(grid: grid, unit: .chain(level: 3), placements: [placement])
        
        // When
        let vertices = sut.vertices()
        
        // Then
        #expect(vertices.count == 12)
        #expect(vertices.contains([0, 1, 6, 0]))
        #expect(vertices.contains([0, 1, 7, 0]))
        #expect(vertices.contains([0, 1, 12, 0]))
        #expect(vertices.contains([0, 1, 999_999_999_999_999, 0]))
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
    /// Three years to an aeon, of 12, 10^15 and 12 months of 30 days.
    private static let manyMonths = #"""
        {"type": "calendar", "id": "many", "units": [{"name": "aeon"}, {"name": "year", "per": 3},
         {"name": "month", "per": [12, 1000000000000000, 12]}, {"name": "day", "per": 30}]}
        """#
    
    private func placement(at level: Int, in grid: CalendarGrid, _ state: inout UInt64) -> SpanPlacement {
        var keys: [SpanKey] = []
        for current in 0...level where current == level || random(&state, below: 2) == 0 {
            keys.append(SpanKey(level: current, count: BigInteger(random(&state, below: current == 0 ? 3 : 80))))
        }
        
        return SpanPlacement(grid: grid, keys: keys, direction: random(&state, below: 2) == 0 ? .after : .before)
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
    
    /// The least and the greatest of the start `first` places less the one `second` places, over `granules`.
    private func differences(
        _ first: SpanPlacement,
        _ second: SpanPlacement,
        over granules: [[BigInteger]],
        in grid: CalendarGrid
    ) -> (least: BigInteger?, most: BigInteger?) {
        let values = granules.map { grid.start(of: first.placed(from: $0)) - grid.start(of: second.placed(from: $0)) }
        
        return (least: values.min(), most: values.max())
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
    
    /// From each of `starts`, the granules `near` places less those `far` places, and less the granules from the one
    /// `far` places to the next start of the cycle.
    private func differences(
        _ near: SpanPlacement,
        _ far: SpanPlacement,
        from starts: [[BigInteger]],
        in granularity: Granularity
    ) -> [[BigInteger]] {
        let grid = granularity.grid
        let level = granularity.unit.level
        var placed: [BigInteger] = []
        var following: [BigInteger] = []
        for positions in starts {
            let nearIndex = grid.index(of: near.placed(from: positions))
            let farPositions = far.placed(from: positions)
            let farStart = grid.instant(grid.start(of: farPositions))
            guard let next = granularity.next(farStart) else { continue }
            
            placed.append(nearIndex - grid.index(of: farPositions))
            following.append(nearIndex - grid.index(of: grid.positions(holding: grid.own(next), level: level)))
        }
        
        return [placed, following]
    }
    
    /// The levels between the repeating unit and the coarsest from which every unit down has an integer `per`,
    /// whose next unit has an integer `per`.
    private func runs(of grid: CalendarGrid, at level: Int) -> [Int] {
        var fixed = level
        while fixed > 0, case .constant? = grid.calendar.units[fixed].per {
            fixed -= 1
        }
        
        return (grid.repeatingLevel(through: fixed) + 1...fixed).filter { current in
            guard current + 1 < grid.levelCount, case .byParent? = grid.calendar.units[current + 1].per else {
                return true
            }
            
            return false
        }
    }
    
    /// Each pair of vertices alike but at `run`, with no vertex between them there.
    private func edges(of vertices: [[BigInteger]], along run: Int) -> [([BigInteger], [BigInteger])] {
        var lines: [[BigInteger]: [BigInteger]] = [:]
        for vertex in vertices {
            var key = vertex
            key[run] = -1
            lines[key, default: []].append(vertex[run])
        }
        var edges: [([BigInteger], [BigInteger])] = []
        for (key, numbers) in lines {
            let sorted = Array(Set(numbers)).sorted()
            for (low, high) in zip(sorted, sorted.dropFirst()) {
                var from = key
                var to = key
                from[run] = low
                to[run] = high
                edges.append((from, to))
            }
        }
        
        return edges
    }
    
    /// Whether the placed start less the start changes by the same length at each step from `from` to `to`.
    private func isAffine(
        _ placement: SpanPlacement,
        from: [BigInteger],
        to: [BigInteger],
        along run: Int,
        in grid: CalendarGrid
    ) -> Bool {
        var steps: Set<BigInteger> = []
        var point = from
        var previous = grid.start(of: placement.placed(from: point)) - grid.start(of: point)
        while point[run] < to[run] {
            point[run] += 1
            let current = grid.start(of: placement.placed(from: point)) - grid.start(of: point)
            steps.insert(current - previous)
            previous = current
        }
        
        return steps.count <= 1
    }
    
    private func random(_ state: inout UInt64, below bound: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        
        return Int((state >> 33) % UInt64(bound))
    }
}
