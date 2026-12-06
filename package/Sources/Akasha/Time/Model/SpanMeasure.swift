//
//  SpanMeasure.swift
//  Akasha
//

/// A span read against its calendar: its unit, and its keys as granules of chain units from its coarsest, a cycle
/// being coarser than its unit.
struct SpanMeasure {
    // MARK: - Property
    let unit: GridUnit
    let keys: [SpanKey]
    
    // MARK: - Initializer
    init(unit: GridUnit, keys: [SpanKey]) {
        self.unit = unit
        self.keys = keys
    }
    
    /// The span's unit and keys, its finest number one less where `isOrdinal`.
    init(_ span: Span, in grid: CalendarGrid, isOrdinal: Bool) throws(TimeOverflow) {
        var chainKeys: [SpanKey] = []
        var cycle: (unit: GridUnit, count: Int)?
        for member in span.object.members where member.name != "calendar" {
            guard case let .number(number) = member.value, let count = number.integer else { throw TimeOverflow() }
            
            let unit = try grid.unit(named: member.name)
            if case .cycle = unit {
                cycle = (unit, count)
            } else {
                chainKeys.append(SpanKey(level: unit.level, count: count))
            }
        }
        chainKeys.sort { $0.level < $1.level }
        if isOrdinal, let finest = chainKeys.last {
            chainKeys[chainKeys.count - 1] = SpanKey(level: finest.level, count: finest.count - 1)
        } else if isOrdinal, let current = cycle {
            cycle = (current.unit, current.count - 1)
        }
        guard let cycle else {
            guard let finest = chainKeys.last else { throw TimeOverflow() }
            
            self.init(unit: .chain(level: finest.level), keys: chainKeys)
            return
        }
        
        let cycleKey = SpanKey(level: cycle.unit.level, count: try cycle.count.multiplied(by: cycle.unit.stride))
        let unit = chainKeys.last.map { GridUnit.chain(level: $0.level) } ?? cycle.unit
        self.init(unit: unit, keys: [cycleKey] + chainKeys)
    }
    
    // MARK: - Public
    /// The span with each number times `factor`.
    func multiplied(by factor: Int) throws(TimeOverflow) -> SpanMeasure {
        var multiplied: [SpanKey] = []
        for key in keys {
            multiplied.append(SpanKey(level: key.level, count: try key.count.multiplied(by: factor)))
        }
        
        return SpanMeasure(unit: unit, keys: multiplied)
    }
    
    // MARK: - Private
}
