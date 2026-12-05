//
//  SpanMeasure.swift
//  Akasha
//

/// A span read against its calendar: its unit, and its keys as granules of chain units from its coarsest, a cycle
/// being coarser than its unit (AKASHA-3, Spans).
struct SpanMeasure {
    // MARK: - Property
    let unit: GridUnit
    let keys: [SpanKey]
    
    // MARK: - Initializer
    init(unit: GridUnit, keys: [SpanKey]) {
        self.unit = unit
        self.keys = keys
    }
    
    // MARK: - Public
    // MARK: - Private
}
