//
//  SpanOrder.swift
//  Akasha
//

/// Whether two spans make an ordered range: from no granule does the first place past the second, and from some granule
/// the two place different granules. It is decided on one granule of the spans' unit inside each granule of `fixed` in
/// one granule of the repeating unit (`CalendarGrid.repeatingLevel(through:)`), which stand for all: `fixed` is the
/// coarsest unit from which every unit down to the spans' unit has an integer `per`.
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
        
        let level = least.unit.level
        var fixed = level
        while fixed > 0, case .constant? = grid.calendar.units[fixed].per {
            fixed -= 1
        }
        let granularity = Granularity(grid: grid, unit: least.unit)
        let count = grid.descendants(of: grid.repeatingLevel(through: fixed), at: 0, to: fixed)
        var differs = false
        var index: BigInteger = 0
        while index < count {
            let positions = grid.positions(ofIndex: index, level: fixed) + Array(repeating: 0, count: level - fixed)
            let start = grid.instant(grid.start(of: positions))
            index += 1
            for direction in [TimeDirection.after, .before] {
                let near = GranuleStep.placement(granularity, keys: least.keys, direction: direction)
                let far = GranuleStep.placement(granularity, keys: most.keys, direction: direction)
                guard let nearStart = near.apply(start), let farStart = far.apply(start) else {
                    preconditionFailure("a placement step places a start from every start")
                }
                guard direction == .after ? nearStart <= farStart : nearStart >= farStart else { return false }
                
                differs = differs || nearStart != farStart
            }
        }
        
        return differs
    }
    
    // MARK: - Private
}
