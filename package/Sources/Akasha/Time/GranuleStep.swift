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
    /// The start of the granule a span places after or before the one starting at the argument (`SpanPlacement`).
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
            let positions = grid.positions(holding: grid.own(boundary), level: granularity.unit.level)
            let placed = SpanPlacement(grid: grid, keys: keys, direction: direction).placed(from: positions)
            
            return grid.instant(grid.start(of: placed))
        }
    }
    
    // MARK: - Private
}
