//
//  WorldBundle.swift
//  Akasha
//

import Foundation

struct WorldBundle {
    // MARK: - Property
    let url: URL
    
    private var databaseURL: URL {
        url.appending(path: "world.db")
    }
    
    private var notWorld: StageRefusal<ShapeReason> {
        StageRefusal(reasons: [ShapeReason(file: "", field: "", problem: .form)])
    }
    
    // MARK: - Initializer
    init(url: URL) {
        self.url = url
    }
    
    // MARK: - Public
    /// Makes an empty world.
    func create() throws {
        try create(records: [], log: [])
    }
    
    /// Makes a world of the implementation's version that holds `records` and `log`, in one transaction.
    func create(records: [Record], log: [LogEntry]) throws {
        guard !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { throw WorldError.exists }
        
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        do {
            try makeTables(records: records, log: log)
        } catch {
            // Making a world leaves nothing of it where it fails.
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
    
    /// Reads the world within one transaction, so never part of a batch.
    func read() throws -> World {
        do {
            let database = try open()
            try database.execute("BEGIN")
            let world = try WorldReader(database: database).read()
            try database.execute("COMMIT")
            
            return world
        } catch DatabaseError.notDatabase {
            throw notWorld
        }
    }
    
    /// Takes the write lock, then reads the world under it.
    func lock() throws -> WriteLock {
        do {
            let database = try open()
            // Another command's write lock refuses rather than waits; every other lock is waited for.
            database.waitsWhenBusy = false
            try database.execute("BEGIN IMMEDIATE")
            database.waitsWhenBusy = true
            let world = try WorldReader(database: database).read()
            
            return WriteLock(database: database, world: world)
        } catch DatabaseError.busy {
            throw StageRefusal(reasons: [ShapeReason(file: "", field: nil, problem: .locked)])
        } catch DatabaseError.notDatabase {
            throw notWorld
        }
    }
    
    // MARK: - Private
    private func open() throws -> Database {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isFolder),
            isFolder.boolValue
        else {
            throw WorldError.notFolder
        }
        guard FileManager.default.fileExists(atPath: databaseURL.path(percentEncoded: false), isDirectory: &isFolder),
            !isFolder.boolValue
        else {
            throw notWorld
        }
        
        let database = try Database(path: databaseURL.path(percentEncoded: false), creating: false)
        try configure(database)
        
        return database
    }
    
    private func makeTables(records: [Record], log: [LogEntry]) throws {
        let database = try Database(path: databaseURL.path(percentEncoded: false), creating: true)
        try configure(database)
        try database.execute("PRAGMA encoding = 'UTF-8'")
        try database.execute("BEGIN IMMEDIATE")
        try database.execute("CREATE TABLE akasha (version TEXT NOT NULL)")
        try database.execute("CREATE TABLE records (id TEXT NOT NULL PRIMARY KEY, record TEXT NOT NULL)")
        try database.execute(
            """
            CREATE TABLE log (batch INTEGER NOT NULL PRIMARY KEY, rationale TEXT NOT NULL, ops TEXT NOT NULL, \
            added TEXT NOT NULL, replaced TEXT NOT NULL, deleted TEXT NOT NULL)
            """
        )
        try database.execute("INSERT INTO akasha (version) VALUES (?1)", [DatabaseValue(Version.implementation.text)])
        let writer = JSONWriter(form: .compact)
        for record in records {
            try database.execute(
                "INSERT INTO records (id, record) VALUES (?1, ?2)",
                [DatabaseValue(record.id), DatabaseValue(writer.write(.object(record.object)))]
            )
        }
        for entry in log {
            try database.execute(
                "INSERT INTO log (batch, rationale, ops, added, replaced, deleted) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                [
                    .integer(Int64(entry.batch)),
                    DatabaseValue(entry.rationale),
                    DatabaseValue(writer.write(.array(entry.operations))),
                    DatabaseValue(writer.write(.array(entry.added.map { .string($0) }))),
                    DatabaseValue(writer.write(.array(entry.replaced.map { .string($0) }))),
                    DatabaseValue(writer.write(.array(entry.deleted.map { .string($0) })))
                ]
            )
        }
        try database.execute("COMMIT")
    }
    
    /// A commit is written out to the storage device before it returns: `FULL` syncs at each commit, and on macOS
    /// only `fullfsync` makes the device write out its cache.
    private func configure(_ database: Database) throws {
        try database.execute("PRAGMA synchronous = FULL")
        try database.execute("PRAGMA fullfsync = ON")
    }
}
