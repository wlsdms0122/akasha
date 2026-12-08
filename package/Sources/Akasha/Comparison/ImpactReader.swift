//
//  ImpactReader.swift
//  Akasha
//

/// Reads the impact of an accepted batch from the world before and the world after. `records`, `moved` and `order` are
/// of the records and the one world clock, and are read once; `age`, `fluent`, `truth` and `open` are read in each
/// branch of either world, or in the one branch, `nil`, where neither has branches, each over the records of the parts
/// the batch's records lie in (`RecordParts`), as no other record reads them. Where the world before does not pass the
/// phases, there is nothing to compare with, and the impact is its `records` alone.
struct ImpactReader {
    // MARK: - Property
    private let before: WorldHistory?
    private let after: WorldHistory
    /// The ids of the records the batch put.
    private let puts: Set<String>
    
    // MARK: - Initializer
    init(before: WorldHistory?, after: WorldHistory, puts: Set<String>) {
        self.before = before
        self.after = after
        self.puts = puts
    }
    
    // MARK: - Public
    /// `changes` the batch's records part, in ascending code point order of their ids.
    func impact(of changes: [RecordChange]) -> Impact {
        let records = changes.map { change in
            guard case let .added(id, _) = change, after.canon.record(id)?.event != nil else { return change }
            
            return RecordChange.added(id, range: range(of: id).json)
        }
        guard let before else { return Impact(records: records) }
        
        let reached = RecordParts([before.canon, after.canon]).records(reaching: changes.map(\.id))
        let moved = MoveReader(before: before, after: after).moved(puts: puts)
        let order = OrderReader(before: before, after: after).changes(moved: moved.map(\.id))
        let branches = Set(before.canon.branches).union(after.canon.branches)
        let read: [String?] = branches.isEmpty ? [nil] : branches.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        let ages = AgeReader(before: before, after: after, records: reached)
        let age = read.flatMap { ages.changes(in: $0) }.sorted { isOrdered($0, before: $1) }
        let fluent = FluentReader(before: before, after: after, records: reached).changes(in: read)
        let truth = TruthReader(before: before, after: after, records: reached).changes(in: read)
        let open = OpenChangeReader(before: before, after: after, records: reached).changes(in: read)
        
        return Impact(
            records: records,
            moved: moved,
            order: order,
            age: age,
            fluent: fluent,
            truth: truth,
            open: open
        )
    }
    
    // MARK: - Private
    /// An event's range: its start's `earliest` and its end's `latest`.
    private func range(of event: String) -> TimeRange {
        let start = after.history.timeRange(of: .event(event, .start))
        let end = after.history.timeRange(of: .event(event, .end))
        
        return TimeRange(earliest: start.earliest, latest: end.latest)
    }
    
    /// By `event`, `entity`, `stage`, `nil` first, and `branch`, each in ascending code point order.
    private func isOrdered(_ change: AgeChange, before other: AgeChange) -> Bool {
        let keys = [change.event, change.entity, change.stage, change.branch]
        let otherKeys = [other.event, other.entity, other.stage, other.branch]
        for (key, otherKey) in zip(keys, otherKeys) where key != otherKey {
            guard let key else { return true }
            guard let otherKey else { return false }
            
            return key.utf8.lexicographicallyPrecedes(otherKey.utf8)
        }
        
        return false
    }
}
