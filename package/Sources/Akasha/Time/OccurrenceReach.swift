//
//  OccurrenceReach.swift
//  Akasha
//

/// The first occurrence of a recurrence from which on the windows from every granule of a granularity, each from the
/// granule `least` times the occurrence places to the one `most` times it places, all meet the next where they widen,
/// and are all empty where they narrow. The windows `count` occurrences apart lie a length apart at each end, the far
/// end's the longer where they widen, so where `count` occurrences in a row do so, all after do.
struct OccurrenceReach {
    // MARK: - Property
    private let least: SpanMeasure
    private let most: SpanMeasure
    private let isWidening: Bool
    
    // MARK: - Initializer
    init(least: SpanMeasure, most: SpanMeasure, isWidening: Bool) {
        self.least = least
        self.most = most
        self.isWidening = isWidening
    }
    
    // MARK: - Public
    /// The occurrence, its windows repeating after `count` occurrences; `nil` where it or `count` is past `limit`.
    func reach(in granularity: Granularity, count: BigInteger, within limit: Int) -> Int? {
        guard count <= BigInteger(limit) else { return nil }
        
        var run: BigInteger = 0
        var occurrence: BigInteger = 0
        while occurrence < BigInteger(limit) + count {
            run = holds(at: occurrence, in: granularity) ? run + 1 : 0
            if run == count {
                return Int(occurrence + 1 - count)
            }
            occurrence += 1
        }
        
        return nil
    }
    
    /// Whether the windows of `occurrence` from every granule of `granularity` meet those of the next where they widen,
    /// and are empty where they narrow.
    func holds(at occurrence: BigInteger, in granularity: Granularity) -> Bool {
        let grid = granularity.grid
        let near = SpanPlacement(grid: grid, keys: least.multiplied(by: occurrence).keys, direction: .after)
        let far = SpanPlacement(grid: grid, keys: most.multiplied(by: occurrence).keys, direction: .after)
        let next = SpanPlacement(grid: grid, keys: least.multiplied(by: occurrence + 1).keys, direction: .after)
        for positions in places(of: granularity, placing: [near, far, next]) {
            let nearStart = grid.instant(grid.start(of: near.placed(from: positions)))
            let farStart = grid.instant(grid.start(of: far.placed(from: positions)))
            guard isWidening else {
                guard nearStart > farStart else { return false }
                
                continue
            }
            
            let nextStart = grid.instant(grid.start(of: next.placed(from: positions)))
            guard let following = granularity.next(farStart) else {
                preconditionFailure("an admitted granule has a next one")
            }
            guard nearStart <= farStart, nextStart <= following else { return false }
        }
        
        return true
    }
    
    // MARK: - Private
    /// The positions of granules of `granularity` that stand for all where `placements` place granules after them. For
    /// a chain, the vertices of `PlacementCells` cut by each placement and by it one granule on, as the granule after
    /// a placed one is. For a cycle, the starts within the common length of its period and a granule of the repeating
    /// unit (`CalendarGrid.repeatingLevel(through:)`): spans place granules that far apart from starts that far apart.
    private func places(of granularity: Granularity, placing placements: [SpanPlacement]) -> [[BigInteger]] {
        let grid = granularity.grid
        let level = granularity.unit.level
        guard case .chain = granularity.unit else {
            let repeating = grid.instant(grid.lengths[grid.repeatingLevel(through: level)][0])
            let length = Periodicity(count: 1, length: repeating).common(with: granularity).length
            var places: [[BigInteger]] = []
            var place = granularity.ceil(0)
            while let start = place, start < length {
                places.append(grid.positions(holding: grid.own(start), level: level))
                place = granularity.next(start)
            }
            
            return places
        }
        
        let cut = placements + placements.map { $0.next(at: level) }
        
        return PlacementCells(grid: grid, level: level, placements: cut).vertices()
    }
}
