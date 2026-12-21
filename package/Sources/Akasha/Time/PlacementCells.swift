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
    private let unit: GridUnit
    private let placements: [SpanPlacement]
    
    // MARK: - Initializer
    init(grid: CalendarGrid, unit: GridUnit, placements: [SpanPlacement]) {
        self.grid = grid
        self.unit = unit
        self.placements = placements
    }
    
    // MARK: - Public
    /// The positions of the granules of the unit's level at the ends of every cell, a cell being a product of
    /// stretches. For a cycle, the first granules of its granules: each point within its stride of an end, moved by
    /// the shift that makes it one where some does.
    func vertices() -> [[BigInteger]] {
        let level = unit.level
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
        
        let vertices = points.flatMap { vertices(of: $0, along: runs) }
        guard case let .cycle(_, per, start) = unit else { return vertices }
        
        let shifts = shifts(per: per, repeating: repeating, fixed: fixed)
        
        return vertices.compactMap { point in
            let index = grid.index(of: point)
            let residue = start - index - (start - index).flooredDivision(by: per) * per
            
            return shifts[residue].map { grid.positions(ofIndex: index + $0, level: level) }
        }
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
    
    /// The first and last number of each stretch of the number at `run` inside its parent, all else as in `point`, and
    /// every number within the unit's stride of either: points a stride apart in each number are all a cycle's starts
    /// or none, so the starts in a cell are a product of such steps, whose ends lie that near the cell's.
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
            var end = number
            while end <= last {
                ends.append(end)
                end += 1
                if end == number + unit.stride {
                    end = max(end, last + 1 - unit.stride)
                }
            }
            number = last + 1
        }
        
        return ends
    }
    
    /// For each remainder of `per`, a count of granules of the unit's level, all inside one granule of the unit at
    /// `fixed` or whole granules of the repeating unit, that is that remainder: a granule that many after one whose
    /// numbers below `fixed` are 0 holds the same numbers between, and spans place granules as far from both.
    private func shifts(per: BigInteger, repeating: Int, fixed: Int) -> [BigInteger: BigInteger] {
        let repeatingLength = grid.descendants(of: repeating, at: 0, to: unit.level)
        let fixedLength = grid.descendants(of: fixed, at: 0, to: unit.level)
        var shifts: [BigInteger: BigInteger] = [:]
        var granules: BigInteger = 0
        while granules < per {
            var inside: BigInteger = 0
            while inside < min(fixedLength, per) {
                let shift = inside + granules * repeatingLength
                let residue = shift - shift.flooredDivision(by: per) * per
                if shifts[residue] == nil {
                    shifts[residue] = shift
                }
                inside += 1
            }
            granules += 1
        }
        
        return shifts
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
