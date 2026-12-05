//
//  Acceptance.swift
//  Akasha
//

/// A batch the stages accept: what the world keeps of it, and its impact.
struct Acceptance {
    // MARK: - Property
    let batch: AcceptedBatch
    let impact: Impact
    
    // MARK: - Initializer
    /// `batch` applied to `copy`, with its impact.
    init(batch: Batch, copy: WorldCopy, impact: Impact) {
        let changes = copy.changes
        let added: [Record] = changes.compactMap { change in
            guard case let .added(id, _) = change else { return nil }
            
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
        self.impact = impact
    }
    
    // MARK: - Public
    // MARK: - Private
}
