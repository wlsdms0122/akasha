//
//  WriteLock.swift
//  Akasha
//

/// Held from `WorldBundle.lock()` until the batch is written or released, once; its connection closing rolls back
/// what it has not committed.
struct WriteLock: ~Copyable {
    // MARK: - Property
    let world: World
    
    private let database: Database
    
    // MARK: - Initializer
    init(database: Database, world: World) {
        self.database = database
        self.world = world
    }
    
    // MARK: - Public
    consuming func write(_ batch: AcceptedBatch) throws(DatabaseError) {
        let writer = JSONWriter(form: .compact)
        for record in batch.added {
            try database.execute(
                "INSERT INTO records (id, record) VALUES (?1, ?2)",
                [DatabaseValue(record.id), DatabaseValue(writer.write(.object(record.object)))]
            )
        }
        for record in batch.replaced {
            try database.execute(
                "UPDATE records SET record = ?2 WHERE id = ?1",
                [DatabaseValue(record.id), DatabaseValue(writer.write(.object(record.object)))]
            )
        }
        for id in batch.deleted {
            try database.execute("DELETE FROM records WHERE id = ?1", [DatabaseValue(id)])
        }
        
        try database.execute(
            """
            INSERT INTO log (batch, rationale, ops, added, replaced, deleted) \
            VALUES ((SELECT coalesce(max(batch), 0) + 1 FROM log), ?1, ?2, ?3, ?4, ?5)
            """,
            [
                DatabaseValue(batch.rationale),
                DatabaseValue(writer.write(.array(batch.operations))),
                DatabaseValue(writer.write(idArray(batch.added.map(\.id)))),
                DatabaseValue(writer.write(idArray(batch.replaced.map(\.id)))),
                DatabaseValue(writer.write(idArray(batch.deleted)))
            ]
        )
        if world.version < .implementation {
            try database.execute("UPDATE akasha SET version = ?1", [DatabaseValue(Version.implementation.text)])
        }
        try database.execute("COMMIT")
    }
    
    consuming func release() throws(DatabaseError) {
        try database.execute("ROLLBACK")
    }
    
    // MARK: - Private
    private func idArray(_ ids: [String]) -> JSONValue {
        .array(ids.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.map { .string($0) })
    }
}
