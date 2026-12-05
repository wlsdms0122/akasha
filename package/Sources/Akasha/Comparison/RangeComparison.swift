//
//  RangeComparison.swift
//  Akasha
//

/// Compares a point's range before a batch with its range after (AKASHA-1, Acceptance). On one reference calendar the
/// ranges differ when their written forms differ. Where the reference calendars are not equal, each end is cut to the
/// units the two share from the first and read on the calendar after, and the ranges differ when a cut end differs; an
/// old end the calendar after does not hold, or any old end where they share no unit, shifts the point.
///
/// An end is compared as the positions of its granule, coarsest first, which order granules as time does: on one
/// calendar the granule of the last unit alone, and across calendars its positions in the units they share.
struct RangeComparison {
    // MARK: - Property
    private let old: History
    private let new: History
    /// How many units the reference calendars share from the first where they are not equal; `nil` where they are.
    private let sharedCount: Int?
    
    // MARK: - Initializer
    init(old: History, new: History) {
        self.old = old
        self.new = new
        let oldCalendar = old.reference?.calendar
        let newCalendar = new.reference?.calendar
        if oldCalendar == newCalendar {
            self.sharedCount = nil
        } else {
            let pairs = zip(oldCalendar?.units ?? [], newCalendar?.units ?? [])
            self.sharedCount = pairs.prefix { $0.name.utf8.elementsEqual($1.name.utf8) }.count
        }
    }
    
    // MARK: - Public
    func move(of point: TimePoint) -> PointMove {
        let oldRange = old.timeRange(of: point)
        let newRange = new.timeRange(of: point)
        let change: RangeChange?
        if let sharedCount {
            change = cutChange(of: point, sharing: sharedCount)
        } else if oldRange.json == newRange.json {
            change = nil
        } else {
            let oldEnds = ends(of: point, in: old)
            let newEnds = ends(of: point, in: new)
            change = self.change(
                from: (oldEnds.earliest.map { [$0] }, oldEnds.latest.map { [$0] }),
                to: (newEnds.earliest.map { [$0] }, newEnds.latest.map { [$0] })
            )
        }
        
        return PointMove(old: oldRange.json, new: newRange.json, change: change)
    }
    
    // MARK: - Private
    /// The granules of the reference calendar's last unit its range names, as `History.timeRange(of:)` writes them,
    /// `nil` where unbounded.
    private func ends(of point: TimePoint, in history: History) -> (earliest: Int?, latest: Int?) {
        let range = history.range(of: point)
        let latest = range?.most.map { most in most.isStrict && most.value > Int.min ? most.value - 1 : most.value }
        
        return (range?.least?.value, latest)
    }
    
    private func cutChange(of point: TimePoint, sharing count: Int) -> RangeChange? {
        let oldEnds = ends(of: point, in: old)
        let newEnds = ends(of: point, in: new)
        var oldCut: [[Int]?] = []
        for end in [oldEnds.earliest, oldEnds.latest] {
            guard let end else {
                oldCut.append(nil)
                continue
            }
            guard let carried = carried(end, count: count) else { return .shifted }
            
            oldCut.append(carried)
        }
        let newCut = [newEnds.earliest, newEnds.latest].map { end in end.flatMap { cut($0, count: count) } }
        guard oldCut != newCut else { return nil }
        
        return change(from: (oldCut[0], oldCut[1]), to: (newCut[0], newCut[1]))
    }
    
    /// The positions on the calendar after of the date its granule names in the first `count` units of the calendar
    /// before; `nil` where the calendar after holds no such date, or the calendars share no unit.
    private func carried(_ instant: Int, count: Int) -> [Int]? {
        guard
            count > 0,
            let oldGrid = old.reference,
            let newGrid = new.reference,
            let positions = try? oldGrid.positions(holding: oldGrid.own(instant), level: count - 1)
        else {
            return nil
        }
        
        var carried: [Int] = []
        for (level, position) in positions.enumerated() {
            let shift = oldGrid.calendar.units[level].first.subtractingReportingOverflow(
                newGrid.calendar.units[level].first
            )
            let moved = position.addingReportingOverflow(shift.partialValue)
            guard !shift.overflow, !moved.overflow else { return nil }
            
            if level > 0 {
                let count = newGrid.childCount(level - 1, at: carried[level - 1])
                guard moved.partialValue >= 0, moved.partialValue < count else { return nil }
            }
            carried.append(moved.partialValue)
        }
        
        return carried
    }
    
    /// The positions on the calendar after of its granule in the first `count` units.
    private func cut(_ instant: Int, count: Int) -> [Int]? {
        guard let grid = new.reference else { return nil }
        guard count > 0 else { return [] }
        
        return try? grid.positions(holding: grid.own(instant), level: count - 1)
    }
    
    /// Ends compared as positions, `nil` where unbounded.
    private func change(
        from old: (earliest: [Int]?, latest: [Int]?),
        to new: (earliest: [Int]?, latest: [Int]?)
    ) -> RangeChange {
        if lies(new, inside: old) {
            return .narrowed
        }
        if lies(old, inside: new) {
            return .widened
        }
        
        return .shifted
    }
    
    private func lies(
        _ inner: (earliest: [Int]?, latest: [Int]?),
        inside outer: (earliest: [Int]?, latest: [Int]?)
    ) -> Bool {
        let isAfterStart = outer.earliest.map { bound in
            inner.earliest.map { !$0.lexicographicallyPrecedes(bound) } ?? false
        } ?? true
        let isBeforeEnd = outer.latest.map { bound in
            inner.latest.map { !bound.lexicographicallyPrecedes($0) } ?? false
        } ?? true
        
        return isAfterStart && isBeforeEnd
    }
}
