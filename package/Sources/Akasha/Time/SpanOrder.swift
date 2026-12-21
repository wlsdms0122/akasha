//
//  SpanOrder.swift
//  Akasha
//

/// Whether two spans make an ordered range: from no granule does the first place past the second, and from some granule
/// the two place different granules. It is decided at the vertices of `PlacementCells`: on each cell the two place
/// granules an affine length from the start, so their difference is least and greatest at a vertex.
struct SpanOrder {
    // MARK: - Property
    private let grid: CalendarGrid
    
    // MARK: - Initializer
    init(grid: CalendarGrid) {
        self.grid = grid
    }
    
    // MARK: - Public
    func isOrderedRange(from least: SpanMeasure, to most: SpanMeasure) -> Bool {
        guard least.unit == most.unit else { return false }
        
        let directions = [TimeDirection.after, .before]
        let nears = directions.map { SpanPlacement(grid: grid, keys: least.keys, direction: $0) }
        let fars = directions.map { SpanPlacement(grid: grid, keys: most.keys, direction: $0) }
        let cells = PlacementCells(grid: grid, level: least.unit.level, placements: nears + fars)
        var differs = false
        for positions in cells.vertices() {
            for (direction, (near, far)) in zip(directions, zip(nears, fars)) {
                let nearStart = grid.start(of: near.placed(from: positions))
                let farStart = grid.start(of: far.placed(from: positions))
                guard direction == .after ? nearStart <= farStart : nearStart >= farStart else { return false }
                
                differs = differs || nearStart != farStart
            }
        }
        
        return differs
    }
    
    // MARK: - Private
}
