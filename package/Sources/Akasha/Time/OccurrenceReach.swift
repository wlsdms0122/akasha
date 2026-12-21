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
    /// The positions of granules of `granularity` that stand for all where `placements` place granules after them: the
    /// vertices of `PlacementCells` cut by each placement and by it one granule on, as the granule after a placed one
    /// is. For a cycle, the start after a placed granule is the start it is placed from a whole number of strides on,
    /// so on starts a stride apart in each number it too moves affinely.
    private func places(of granularity: Granularity, placing placements: [SpanPlacement]) -> [[BigInteger]] {
        let level = granularity.unit.level
        let cut = placements + placements.map { $0.next(at: level) }
        
        return PlacementCells(grid: granularity.grid, unit: granularity.unit, placements: cut).vertices()
    }
}
