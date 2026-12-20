//
//  GranuleStep.swift
//  Akasha
//

/// A map from a start of `source` to another of its starts that never moves back as its argument moves on, so a bound
/// on either carries through it to the other.
enum GranuleStep: Equatable {
    // MARK: - Property
    /// The start of the next granule.
    case next(Granularity)
    /// The start of the granule a span places after or before the one starting at the argument, key by key from its
    /// coarsest, each finer number kept but past its parent's last, which it then is.
    case placement(Granularity, keys: [SpanKey], direction: TimeDirection)
    
    var source: Granularity {
        switch self {
        case let .next(granularity):
            return granularity
            
        case let .placement(granularity, _, _):
            return granularity
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    func apply(_ boundary: BigInteger) -> BigInteger? {
        switch self {
        case let .next(granularity):
            return granularity.next(boundary)
            
        case let .placement(granularity, keys, direction):
            let grid = granularity.grid
            let level = granularity.unit.level
            var positions = grid.positions(holding: grid.own(boundary), level: level)
            for key in keys {
                let index = grid.index(of: Array(positions[0...key.level]))
                let moved = direction == .after ? index + key.count : index - key.count
                var placed = grid.positions(ofIndex: moved, level: key.level)
                for current in stride(from: key.level + 1, through: level, by: 1) {
                    let last = BigInteger(grid.childCount(current - 1, at: placed[current - 1]) - 1)
                    placed.append(min(positions[current], last))
                }
                positions = placed
            }
            
            return grid.instant(grid.start(of: positions))
        }
    }
    
    // MARK: - Private
}
