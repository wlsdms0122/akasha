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
    
    // MARK: - Private
    /// The placed positions, and the room of the number at `level` where given: a number that grows with it stops at
    /// its parent's last, and one kept below a last stops there, and is that last on past it.
    private func walk(
        from positions: [BigInteger],
        moving level: Int?
    ) -> (positions: [BigInteger], room: BigInteger?) {
        var positions = positions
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
                placed.append(min(positions[current], last))
            }
            positions = placed
        }
        
        return (positions: positions, room: room)
    }
    
    /// The last number at `level` inside the parent `positions` names down to the level before it.
    private func last(_ level: Int, under positions: [BigInteger]) -> BigInteger {
        BigInteger(grid.childCount(level - 1, at: positions[level - 1]) - 1)
    }
    
    private static func least(_ room: BigInteger?, _ other: BigInteger) -> BigInteger {
        room.map { min($0, other) } ?? other
    }
}
