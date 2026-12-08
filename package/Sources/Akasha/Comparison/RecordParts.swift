//
//  RecordParts.swift
//  Akasha
//

/// The records of two worlds, held by part. A record reads another only by naming it, and an event selector with
/// `during` alone picks events anywhere, so it reads every event; calendars and branches, which every record reads
/// unnamed, join no part, as node 0 joins no component. The records other than those so joined, in either world, make a
/// part, and whatever is read of a part's records reads that part, the calendars and the branches alone.
struct RecordParts {
    // MARK: - Property
    /// For each record, a record of its part.
    private var parents: [String: String] = [:]
    /// The calendars and the branches of either world.
    private let shared: Set<String>
    
    // MARK: - Initializer
    init(_ canons: [Canon]) {
        let records = canons.flatMap(\.records)
        shared = Set(records.filter(Self.isShared).map(\.id))
        let events = Set(records.filter { $0.event != nil }.map(\.id)).sorted()
        for record in records where !shared.contains(record.id) {
            join(record.id, record.id)
            for reference in record.references where !shared.contains(reference.target) {
                join(record.id, reference.target)
            }
            if Self.selectsAnywhere(record), let first = events.first {
                for event in events {
                    join(first, event)
                }
                join(record.id, first)
            }
        }
    }
    
    // MARK: - Public
    /// The records of the parts holding `changed`; `nil` where one is a calendar or a branch, as every record reads it.
    func records(reaching changed: [String]) -> Set<String>? {
        guard changed.allSatisfy({ !shared.contains($0) }) else { return nil }
        
        let reached = Set(changed.map(root))
        
        return Set(parents.keys.filter { reached.contains(root($0)) })
    }
    
    // MARK: - Private
    private mutating func join(_ record: String, _ other: String) {
        let (one, two) = (find(record), find(other))
        if one != two {
            parents[two] = one
        }
    }
    
    private mutating func find(_ record: String) -> String {
        var record = record
        if parents[record] == nil {
            parents[record] = record
        }
        while let parent = parents[record], parent != record {
            parents[record] = parents[parent] ?? parent
            record = parent
        }
        
        return record
    }
    
    /// Whether the record is a calendar or a branch.
    private static func isShared(_ record: CanonRecord) -> Bool {
        switch record.form {
        case .calendar, .branch:
            return true
            
        default:
            return false
        }
    }
    
    /// Whether one of the record's `learns` effects is of an event selector that names neither an entity nor a place.
    private static func selectsAnywhere(_ record: CanonRecord) -> Bool {
        (record.event?.effects ?? []).contains { effect in
            guard case let .learns(_, _, .selected(selector), _, _, _, _) = effect else { return false }
            
            return selector.entity == nil && selector.place == nil
        }
    }
    
    private func root(_ record: String) -> String {
        var record = record
        while let parent = parents[record], parent != record {
            record = parent
        }
        
        return record
    }
}
