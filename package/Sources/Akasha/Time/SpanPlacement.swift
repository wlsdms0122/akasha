//
//  SpanPlacement.swift
//  Akasha
//

/// A span's keys placed after or before a granule, key by key from its coarsest: a key moves the granules of its unit
/// by its count, and each finer number is kept but past its parent's last, which it then is.
struct SpanPlacement {
    // MARK: - Property
    let grid: CalendarGrid
    let keys: [SpanKey]
    let direction: TimeDirection
    
    // MARK: - Initializer
    init(grid: CalendarGrid, keys: [SpanKey], direction: TimeDirection) {
        self.grid = grid
        self.keys = keys
        self.direction = direction
    }
    
    // MARK: - Public
    /// The positions of the granule it places from the granule at `positions`, of the same unit.
    func placed(from positions: [BigInteger]) -> [BigInteger] {
        walk(from: positions, moving: nil).positions
    }
    
    /// How far the number at `level` of `positions` can grow, all else kept, with every number it places either
    /// growing with it or kept: `nil` where without end. The granules of `level` are alike, and it grows within its
    /// parent.
    func room(from positions: [BigInteger], moving level: Int) -> BigInteger? {
        walk(from: positions, moving: level).room
    }
    
    /// The placement of the granule after the one it places, its granules being of the unit at `level`, at or after
    /// the unit of every key.
    func next(at level: Int) -> SpanPlacement {
        let step: BigInteger = direction == .after ? 1 : -1
        var keys = keys
        if let last = keys.last, last.level == level {
            keys[keys.count - 1] = SpanKey(level: level, count: last.count + step)
        } else {
            keys.append(SpanKey(level: level, count: step))
        }
        
        return SpanPlacement(grid: grid, keys: keys, direction: direction)
    }
    
    /// The granules of the unit at `level`, which no key is after, in classes by how far past its parent's last each
    /// number of theirs is where a key keeps it: of two granules of one class, or any two inside them, the placement
    /// moves neither past the other. A single class is every granule; `nil` past `granule_steps` of the numbers read.
    func classes(at level: Int) -> [GranuleRuns]? {
        let limits = ResourceLimits.current
        let repeating = grid.repeatingLevel(through: level)
        let parents = grid.descendants(of: repeating, at: 0, to: level - 1)
        let period = grid.descendants(of: repeating, at: 0, to: level)
        var order: [[BigInteger]] = []
        var runs: [[BigInteger]: [ClosedRange<BigInteger>]] = [:]
        var index: BigInteger = 0
        var reads: BigInteger = 0
        var parent: BigInteger = 0
        while parent < parents {
            var positions = grid.positions(ofIndex: parent, level: level - 1) + [0]
            let end = index + BigInteger(grid.childCount(level - 1, at: positions[level - 1]))
            while index < end {
                reads += 1
                guard limits.allows(reads, within: .granuleSteps) else { return nil }
                
                let walk = walk(from: positions, moving: level)
                // Each number past a last is a class of its own.
                let last = walk.isMoving ? min(index + (walk.room ?? 0), end - 1) : index
                if runs[walk.excess] == nil {
                    order.append(walk.excess)
                }
                if let run = runs[walk.excess]?.last, run.upperBound == index - 1 {
                    runs[walk.excess]?.removeLast()
                    runs[walk.excess, default: []].append(run.lowerBound...last)
                } else {
                    runs[walk.excess, default: []].append(index...last)
                }
                positions[level] += last + 1 - index
                index = last + 1
            }
            parent += 1
        }
        
        return order.map { GranuleRuns(level: level, period: period, runs: runs[$0] ?? []) }
    }
    
    // MARK: - Private
    /// The placed positions; how far past its parent's last each number a key keeps is, key by key; and the room of
    /// the number at `level` where given, and whether it still moves the one placed: a number that grows with it stops
    /// at its parent's last, and one kept below a last stops there, and is that last on past it.
    private func walk(
        from positions: [BigInteger],
        moving level: Int?
    ) -> (positions: [BigInteger], excess: [BigInteger], room: BigInteger?, isMoving: Bool) {
        var positions = positions
        var excess: [BigInteger] = []
        var isMoving = level != nil
        var room: BigInteger?
        for key in keys {
            let index = grid.index(of: Array(positions[0...key.level]))
            let moved = direction == .after ? index + key.count : index - key.count
            var placed = grid.positions(ofIndex: moved, level: key.level)
            if let level, isMoving, key.level >= level {
                room = Self.least(room, last(level, under: placed) - placed[level])
            }
            for current in stride(from: key.level + 1, to: positions.count, by: 1) {
                let last = last(current, under: placed)
                if let level, isMoving, current == level {
                    if positions[current] <= last {
                        room = Self.least(room, last - positions[current])
                    } else {
                        isMoving = false
                    }
                }
                excess.append(max(positions[current] - last, 0))
                placed.append(min(positions[current], last))
            }
            positions = placed
        }
        
        return (positions: positions, excess: excess, room: room, isMoving: isMoving)
    }
    
    /// The last number at `level` inside the parent `positions` names down to the level before it.
    private func last(_ level: Int, under positions: [BigInteger]) -> BigInteger {
        BigInteger(grid.childCount(level - 1, at: positions[level - 1]) - 1)
    }
    
    private static func least(_ room: BigInteger?, _ other: BigInteger) -> BigInteger {
        room.map { min($0, other) } ?? other
    }
}
