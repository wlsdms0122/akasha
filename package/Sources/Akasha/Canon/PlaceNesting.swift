//
//  PlaceNesting.swift
//  Akasha
//

/// The places' `within`, which forms no cycle between places (AKASHA-11, Event fields read here).
struct PlaceNesting {
    // MARK: - Property
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// One reason for each place in a cycle, at its `within`.
    func reasons(in canon: Canon, copy: WorldCopy) -> [ShapeReason] {
        canon.records.compactMap { record in
            guard isInCycle(record.id, in: canon) else { return nil }
            
            return copy.reason(about: record.id, field: "/within", problem: .cycle)
        }
    }
    
    // MARK: - Private
    private func isInCycle(_ id: String, in canon: Canon) -> Bool {
        var visited: Set<String> = []
        var current = canon.record(id)?.entity?.within
        while let place = current, !visited.contains(place) {
            guard place != id else { return true }
            
            visited.insert(place)
            current = canon.record(place)?.entity?.within
        }
        
        return false
    }
}
