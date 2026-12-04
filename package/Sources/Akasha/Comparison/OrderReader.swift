//
//  OrderReader.swift
//  Akasha
//

// Reads an impact's `order` (AKASHA-1, Acceptance): every pair of events, at least one of them moved or new, whose
// order differs before and after a batch, or, where one is new, whose order after is not `open`. An event is new where
// the world before holds no event of its id. The order is of the one world clock, so the part is read once in a world
// with branches.
struct OrderReader {
    // MARK: - Property
    private let before: WorldHistory
    private let after: WorldHistory
    
    // MARK: - Initializer
    init(before: WorldHistory, after: WorldHistory) {
        self.before = before
        self.after = after
    }
    
    // MARK: - Public
    // By `a`, then `b`, the lesser id `a`; `moved` the ids of the moved events.
    func changes(moved: [String]) -> [OrderChange] {
        let existing = Set(before.events)
        let events = after.events
        let new = Set(events.filter { !existing.contains($0) })
        let subjects = Set(moved).union(new)
        var changes: [OrderChange] = []
        for (index, first) in events.enumerated() {
            for second in events[(index + 1)...] where subjects.contains(first) || subjects.contains(second) {
                let order = self.order(first, second, in: after.history)
                if new.contains(first) || new.contains(second) {
                    if order != .open {
                        changes.append(OrderChange(first: first, second: second, old: nil, new: order))
                    }
                } else {
                    let old = self.order(first, second, in: before.history)
                    if old != order {
                        changes.append(OrderChange(first: first, second: second, old: old, new: order))
                    }
                }
            }
        }
        
        return changes
    }
    
    // MARK: - Private
    private func order(_ first: String, _ second: String, in history: History) -> EventOrder {
        if precedes(first, second, in: history) {
            return .before
        }
        if precedes(second, first, in: history) {
            return .after
        }
        
        return .open
    }
    
    // Whether `first` ends no later than `second` starts in every history: no distance from the one point to the other
    // is below 0.
    private func precedes(_ first: String, _ second: String, in history: History) -> Bool {
        guard let least = history.distance(from: .event(first, .end), to: .event(second, .start))?.least else {
            return false
        }
        
        return least.value >= 0
    }
}
