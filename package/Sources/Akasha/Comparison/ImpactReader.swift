//
//  ImpactReader.swift
//  Akasha
//

/// Reads the impact of an accepted batch from the world before and the world after. `age`, `fluent`, `truth` and `open`
/// are read in each branch, over the records whose entries the batch may reach (`RecordParts`), or every record where a
/// world's history is not found, as every entry reads that. A record replaced in fields Akasha computes nothing from
/// reaches none, and where every change is such, the two worlds have the same histories and the impact is its
/// `records` alone, as it is where the world before does not pass the phases.
struct ImpactReader {
    // MARK: - Property
    private let before: () -> WorldHistory?
    private let after: WorldHistory
    /// The ids of the records the batch put.
    private let puts: Set<String>
    
    // MARK: - Initializer
    init(before: @escaping () -> WorldHistory?, after: WorldHistory, puts: Set<String>) {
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
        let reaching = changes.filter(reaches).map(\.id)
        guard !reaching.isEmpty, let before = before() else { return Impact(records: records) }
        
        let isFound = before.supervaluation.isFound && after.supervaluation.isFound
        let reached = isFound ? RecordParts([before.canon, after.canon]).records(reaching: reaching) : nil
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
    /// Whether the change may reach an item of the impact: it adds or deletes the record, or replaces it in a field
    /// Akasha reads. A replaced record keeps its `type`, else `/type` differs, so its form after names its fields.
    private func reaches(_ change: RecordChange) -> Bool {
        guard case let .replaced(id, fields) = change, let form = after.canon.record(id)?.form else { return true }
        
        return fields.contains { field in !form.unreadFields.contains(where: field.isIn) }
    }
    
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
