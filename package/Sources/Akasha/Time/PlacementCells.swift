//
//  PlacementCells.swift
//  Akasha
//

/// Granules of one unit that stand for all where spans are placed from them. Below the coarsest unit from which every
/// unit down has an integer `per`, every number is held in every granule, so the first granule there stands for the
/// rest; above the repeating unit (`CalendarGrid.repeatingLevel(through:)`) one granule stands for all. Between, a
/// number whose next unit counts by parent takes each of its few values, and every other number takes the ends of the
/// stretches on which each placement moves its granule by one length or keeps it, where placements differ affinely.
struct PlacementCells {
    // MARK: - Property
    private let grid: CalendarGrid
    private let level: Int
    private let placements: [SpanPlacement]
    
    // MARK: - Initializer
    init(grid: CalendarGrid, level: Int, placements: [SpanPlacement]) {
        self.grid = grid
        self.level = level
        self.placements = placements
    }
    
    // MARK: - Public
    /// The positions of the granules of `level` at the ends of every cell, a cell being a product of stretches.
    func vertices() -> [[BigInteger]] {
        var fixed = level
        while fixed > 0, case .constant? = grid.calendar.units[fixed].per {
            fixed -= 1
        }
        let repeating = grid.repeatingLevel(through: fixed)
        var points = [Array(repeating: BigInteger(0), count: level + 1)]
        var runs: [Int] = []
        for current in stride(from: repeating + 1, through: fixed, by: 1) {
            guard isCountedByParent(current + 1) else {
                runs.append(current)
                continue
            }
            
            points = points.flatMap { point in
                (0..<grid.childCount(current - 1, at: point[current - 1])).map { number in
                    Self.replacing(current, of: point, with: BigInteger(number))
                }
            }
        }
        
        return points.flatMap { vertices(of: $0, along: runs) }
    }
    
    // MARK: - Private
    /// The vertices from `point` along `runs`, the finest first: the stretches of a number are read with every finer
    /// number at one of its vertices, and those of a finer number do not depend on a coarser one.
    private func vertices(of point: [BigInteger], along runs: [Int]) -> [[BigInteger]] {
        var points = [point]
        for run in runs.reversed() {
            var ends: [BigInteger] = []
            for current in points {
                for end in self.ends(of: run, from: current) where !ends.contains(end) {
                    ends.append(end)
                }
            }
            points = points.flatMap { current in ends.map { Self.replacing(run, of: current, with: $0) } }
        }
        
        return points
    }
    
    /// The first and last number of each stretch of the number at `run` inside its parent, all else as in `point`.
    private func ends(of run: Int, from point: [BigInteger]) -> [BigInteger] {
        let count = BigInteger(grid.childCount(run - 1, at: point[run - 1]))
        var ends: [BigInteger] = []
        var number: BigInteger = 0
        while number < count {
            let positions = Self.replacing(run, of: point, with: number)
            var last = count - 1
            for placement in placements {
                if let room = placement.room(from: positions, moving: run) {
                    last = min(last, number + room)
                }
            }
            ends.append(number)
            if last != number {
                ends.append(last)
            }
            number = last + 1
        }
        
        return ends
    }
    
    /// Whether the unit at `level` counts its granules by their parent's number.
    private func isCountedByParent(_ level: Int) -> Bool {
        guard level < grid.levelCount, case .byParent? = grid.calendar.units[level].per else { return false }
        
        return true
    }
    
    private static func replacing(_ level: Int, of positions: [BigInteger], with number: BigInteger) -> [BigInteger] {
        var positions = positions
        positions[level] = number
        
        return positions
    }
}
