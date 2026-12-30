//
//  WorldWriter.swift
//  Akasha
//

/// Writes a world's records and log into its tables, within the transaction its caller holds.
struct WorldWriter {
    // MARK: - Property
    private let transaction: StoreTransaction
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init(transaction: StoreTransaction) {
        self.transaction = transaction
    }
    
    // MARK: - Public
    /// Writes a world into new tables, `log` in the order accepted.
    func write(_ world: World) throws {
        try transaction.run(InsertVersionOperation(version: world.version))
        for record in world.records {
            try transaction.run(InsertRecordOperation(id: record.id, record: text(record)))
        }
        for entry in world.log {
            try log(
                rationale: entry.rationale,
                operations: entry.operations,
                added: entry.added,
                replaced: entry.replaced,
                deleted: entry.deleted
            )
        }
    }
    
    /// Writes an accepted batch over the world it was accepted against, and the implementation's version where the
    /// world's is earlier.
    func write(_ batch: AcceptedBatch, over world: World) throws {
        for record in batch.added {
            try transaction.run(InsertRecordOperation(id: record.id, record: text(record)))
        }
        for record in batch.replaced {
            try transaction.run(UpdateRecordOperation(id: record.id, record: text(record)))
        }
        for id in batch.deleted {
            try transaction.run(DeleteRecordOperation(id: id))
        }
        
        try log(
            rationale: batch.rationale,
            operations: batch.operations,
            added: batch.added.map(\.id),
            replaced: batch.replaced.map(\.id),
            deleted: batch.deleted
        )
        if world.version < .implementation {
            try transaction.run(UpdateVersionOperation(version: .implementation))
        }
    }
    
    // MARK: - Private
    private func log(
        rationale: String,
        operations: [JSONValue],
        added: [String],
        replaced: [String],
        deleted: [String]
    ) throws {
        try transaction.run(
            InsertLogOperation(
                rationale: rationale,
                operations: writer.write(.array(operations)),
                added: text(added),
                replaced: text(replaced),
                deleted: text(deleted)
            )
        )
    }
    
    private func text(_ record: Record) -> String {
        writer.write(.object(record.object))
    }
    
    /// The ids as a JSON array, in ascending code point order.
    private func text(_ ids: [String]) -> String {
        writer.write(.array(ids.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.map { .string($0) }))
    }
}
