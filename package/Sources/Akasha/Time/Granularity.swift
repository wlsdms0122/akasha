//
//  Granularity.swift
//  Akasha
//

/// The starts of the granules of one unit of a calendar, those `filter` admits where it is given, as instants from
/// the calendar's start in granules of the reference calendar's last unit. A point held to it lies on one of them.
struct Granularity: Hashable {
    // MARK: - Property
    let grid: CalendarGrid
    let unit: GridUnit
    let filter: GranuleFilter?
    
    /// Where every granule has one length and every start is admitted.
    var lattice: Lattice? {
        guard filter == nil, grid.isAlike(unit.level) else { return nil }
        
        return Lattice(step: grid.instant(grid.lengths[unit.level][0]) * unit.stride, phase: start(ofIndex: firstIndex))
    }
    
    private var firstIndex: BigInteger {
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
    /// By its unit and filter alone, as a world's granularities differ in little else.
    func hash(into hasher: inout Hasher) {
        hasher.combine(unit)
        hasher.combine(filter)
    }
    
    /// The shortest and the longest of its granules, in reference granules. A cycle's are `per` times its unit's,
    /// which bound it where its unit's granules differ.
    func lengths() -> ClosedRange<BigInteger> {
        let level = grid.lengths[unit.level]
        
        return grid.instant((level.min() ?? 1) * unit.stride)...grid.instant((level.max() ?? 1) * unit.stride)
    }
    
    /// The latest start not after `instant`, or before it where `isStrict`; `nil` where none is admitted.
    func floor(_ instant: BigInteger, isStrict: Bool = false) -> BigInteger? {
        var index = containingIndex(grid.own(instant))
        if isStrict, start(ofIndex: index) == instant {
            index -= unit.stride
        }
        
        return admitted(from: index, by: -unit.stride)
    }
    
    /// The earliest start not before `instant`, or after it where `isStrict`.
    func ceil(_ instant: BigInteger, isStrict: Bool = false) -> BigInteger? {
        var index = containingIndex(grid.own(instant))
        let start = start(ofIndex: index)
        if start < instant || isStrict && start == instant {
            index += unit.stride
        }
        
        return admitted(from: index, by: unit.stride)
    }
    
    /// The admitted start after or before the start `boundary`.
    func next(_ boundary: BigInteger) -> BigInteger? {
        ceil(boundary, isStrict: true)
    }
    
    func previous(_ boundary: BigInteger) -> BigInteger? {
        floor(boundary, isStrict: true)
    }
    
    /// The index among the granules of `unit.level` of the first one of the granule of `unit` holding `own`.
    func containingIndex(_ own: BigInteger) -> BigInteger {
        let index = grid.index(of: grid.positions(holding: own, level: unit.level))
        
        return firstIndex + (index - firstIndex).flooredDivision(by: unit.stride) * unit.stride
    }
    
    func start(ofIndex index: BigInteger) -> BigInteger {
        grid.instant(grid.start(of: grid.positions(ofIndex: index, level: unit.level)))
    }
    
    // MARK: - Private
    /// The first start from the granule `index` on, in steps of `step`, that the filter admits. A filter admits a
    /// granule by how many children it holds, which its number inside its parent gives; every parent holds as many
    /// granules where those counts differ, so steps run through the numbers they reach within that many.
    private func admitted(from index: BigInteger, by step: BigInteger) -> BigInteger? {
        let parentCount = unit.level == 0 ? 1 : grid.childCount(unit.level - 1, at: 0)
        let limit = filter == nil ? 1 : BigInteger(parentCount)
        var index = index
        var searched: BigInteger = 0
        while searched < limit {
            searched += 1
            let positions = grid.positions(ofIndex: index, level: unit.level)
            if let filter, unit.level + 1 < grid.levelCount {
                guard filter.admits(childCount: grid.childCount(unit.level, at: positions[unit.level])) else {
                    index += step
                    continue
                }
            }
            
            return grid.instant(grid.start(of: positions))
        }
        
        return nil
    }
}
