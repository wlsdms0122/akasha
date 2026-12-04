//
//  Acceptance.swift
//  Akasha
//

// A batch the stages accept: what the world keeps of it, and its impact.
struct Acceptance {
    // MARK: - Property
    let batch: AcceptedBatch
    let impact: Impact
    
    // MARK: - Initializer
    // `batch` applied to `copy`.
    init(batch: Batch, copy: WorldCopy) {
        let changes = copy.changes
        let added: [Record] = changes.compactMap { change in
            guard case let .added(id) = change else { return nil }
            
            return copy.record(id)
        }
        let replaced: [Record] = changes.compactMap { change in
            guard case let .replaced(id, _) = change else { return nil }
            
            return copy.record(id)
        }
        let deleted: [String] = changes.compactMap { change in
            guard case let .deleted(id) = change else { return nil }
            
            return id
        }
        
        self.batch = AcceptedBatch(
            rationale: batch.rationale,
            operations: batch.operations.map(\.json),
            added: added,
            replaced: replaced,
            deleted: deleted
        )
        self.impact = Impact(records: changes)
    }
    
    // MARK: - Public
    // MARK: - Private
}
