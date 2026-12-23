//
//  GranuleStep.swift
//  Akasha
//

/// A map from a start of `source` to another start of its unit that never moves back as its argument moves on, so a
/// bound on either carries through it to the other. One that may move back is given as `pieces`, which a formula holds
/// as a disjunction (`TimeFormula.all(_:)`), so no network holds it.
enum GranuleStep: Hashable {
    // MARK: - Property
    /// The start of the next granule.
    case next(Granularity)
    /// The start of the granule a span places after or before the one starting at the argument (`SpanPlacement`).
    case placement(Granularity, keys: [SpanKey], direction: TimeDirection)
    /// The map that is each of these on its own source's starts, which are apart and together all the starts.
    indirect case pieces([GranuleStep])
    
    var source: Granularity {
        switch self {
        case let .next(granularity):
            return granularity
            
        case let .placement(granularity, _, _):
            return granularity
            
        case let .pieces(steps):
            return Granularity(grid: steps[0].source.grid, unit: steps[0].source.unit)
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
            
        case let .pieces(steps):
            return steps.first { $0.source.ceil(boundary) == boundary }?.apply(boundary)
        }
    }
    
    // MARK: - Private
}
