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
    func create() throws {
        guard !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { throw WorldError.exists }
        
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        do {
            try makeTables()
        } catch {
            // Making a world leaves nothing of it where it fails.
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
    
    // Reads the world within one transaction, so never part of a batch.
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
    
    // Takes the write lock, then reads the world under it.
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
    
    private func makeTables() throws {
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
        try database.execute("COMMIT")
    }
    
    // A commit is written out to the storage device before it returns: `FULL` syncs at each commit, and on macOS
    // only `fullfsync` makes the device write out its cache.
    private func configure(_ database: Database) throws {
        try database.execute("PRAGMA synchronous = FULL")
        try database.execute("PRAGMA fullfsync = ON")
    }
}
