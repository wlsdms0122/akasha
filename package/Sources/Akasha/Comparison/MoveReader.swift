//
//  MoveReader.swift
//  Akasha
//

/// Reads an impact's `moved` (AKASHA-1, Acceptance): every event that exists before and after a batch, either of whose
/// points has a different range. Ranges are of the one world clock, so the part is read once in a world with branches.
struct MoveReader {
    // MARK: - Property
    private let before: WorldHistory
    private let after: WorldHistory
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory) {
        self.before = before
        self.after = after
    }
    
    // MARK: - Public
    /// In ascending code point order of their ids; `puts` the ids the batch put.
    func moved(puts: Set<String>) -> [MovedEvent] {
        let comparison = RangeComparison(old: before.history, new: after.history)
        let existing = Set(before.events)
        
        return after.events.filter { existing.contains($0) }.compactMap { id in
            let start = comparison.move(of: .event(id, .start))
            let end = comparison.move(of: .event(id, .end))
            guard start.change != nil || end.change != nil else { return nil }
            
            return MovedEvent(id: id, isPut: puts.contains(id), start: start, end: end)
        }
    }
    
    // MARK: - Private
}
