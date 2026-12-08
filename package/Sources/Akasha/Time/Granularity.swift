//
//  Granularity.swift
//  Akasha
//

/// The starts of the granules of one unit of a calendar, those `filter` admits where it is given, as instants from
/// the calendar's start in granules of the reference calendar's last unit. A point held to it lies on one of them.
struct Granularity: Equatable {
    // MARK: - Property
    let grid: CalendarGrid
    let unit: GridUnit
    let filter: GranuleFilter?
    
    /// Where every granule has one length and every start is admitted.
    var lattice: Lattice? {
        guard filter == nil, grid.isAlike(unit.level) else { return nil }
        
        guard
            let step = try? grid.instant(grid.lengths[unit.level][0]).multiplied(by: unit.stride),
            let phase = try? start(ofIndex: firstIndex)
        else {
            return nil
        }
        
        return Lattice(step: step, phase: phase)
    }
    
    private var firstIndex: Int {
        guard case let .cycle(_, _, startIndex) = unit else { return 0 }
        
        return startIndex
    }
    
    // MARK: - Initializer
    init(grid: CalendarGrid, unit: GridUnit, filter: GranuleFilter? = nil) {
        self.grid = grid
        self.unit = unit
        self.filter = filter
    }
    
    // MARK: - Public
    /// The shortest and the longest of its granules, in reference granules. A cycle's are `per` times its unit's,
    /// which bound it where its unit's granules differ.
    func lengths() throws(TimeOverflow) -> ClosedRange<Int> {
        let level = grid.lengths[unit.level]
        let shortest = try grid.instant(try (level.min() ?? 1).multiplied(by: unit.stride))
        let longest = try grid.instant(try (level.max() ?? 1).multiplied(by: unit.stride))
        
        return shortest...longest
    }
    
    /// The latest start not after `instant`, or before it where `isStrict`; `nil` where none is admitted.
    func floor(_ instant: Int, isStrict: Bool = false) throws(TimeOverflow) -> Int? {
        var index = try containingIndex(grid.own(instant))
        if isStrict, try start(ofIndex: index) == instant {
            index = try index.subtracting(unit.stride)
        }
        
        return try admitted(from: index, by: -unit.stride)
    }
    
    /// The earliest start not before `instant`, or after it where `isStrict`.
    func ceil(_ instant: Int, isStrict: Bool = false) throws(TimeOverflow) -> Int? {
        var index = try containingIndex(grid.own(instant))
        let start = try start(ofIndex: index)
        if start < instant || isStrict && start == instant {
            index = try index.adding(unit.stride)
        }
        
        return try admitted(from: index, by: unit.stride)
    }
    
    /// The admitted start after or before the start `boundary`.
    func next(_ boundary: Int) throws(TimeOverflow) -> Int? {
        try ceil(boundary, isStrict: true)
    }
    
    func previous(_ boundary: Int) throws(TimeOverflow) -> Int? {
        try floor(boundary, isStrict: true)
    }
    
    /// The index among the granules of `unit.level` of the first one of the granule of `unit` holding `own`.
    func containingIndex(_ own: Int) throws(TimeOverflow) -> Int {
        let index = try grid.index(of: try grid.positions(holding: own, level: unit.level))
        let offset = try index.subtracting(firstIndex).flooredDivision(by: unit.stride)
        
        return try firstIndex.adding(try offset.multiplied(by: unit.stride))
    }
    
    func start(ofIndex index: Int) throws(TimeOverflow) -> Int {
        try grid.instant(try grid.start(of: try grid.positions(ofIndex: index, level: unit.level)))
    }
    
    // MARK: - Private
    /// The first start from the granule `index` on, in steps of `step`, that the filter admits. A filter admits a
    /// granule within every granule of the first unit or never, so a search past that many finds none.
    private func admitted(from index: Int, by step: Int) throws(TimeOverflow) -> Int? {
        let limit = filter == nil ? 1 : try grid.descendants(of: 0, at: 0, to: unit.level).adding(1)
        var index = index
        for _ in 0..<limit {
            let positions = try grid.positions(ofIndex: index, level: unit.level)
            if let filter, unit.level + 1 < grid.levelCount {
                guard filter.admits(childCount: grid.childCount(unit.level, at: positions[unit.level])) else {
                    index = try index.adding(step)
                    continue
                }
            }
            
            return try grid.instant(try grid.start(of: positions))
        }
        
        return nil
    }
}
