//
//  WorldBundle.swift
//  Akasha
//

import Foundation
import enum SQLiteKit.DatabaseError

/// A world's bundle: the folder, and the database in it that holds the world.
struct WorldBundle {
    // MARK: - Property
    let url: URL
    
    private var path: String {
        url.appending(path: "world.db").path(percentEncoded: false)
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
            try SQLiteStorage(path: path).create { transaction in
                let world = World(version: .implementation, records: records, log: log)
                try WorldWriter(transaction: transaction).write(world)
            }
        } catch {
            // Making a world leaves nothing of it where it fails.
            try? FileManager.default.removeItem(at: url)
            throw stopped(error)
        }
    }
    
    /// Reads the world within one transaction, so never part of a batch.
    func read() throws -> World {
        let storage = try storage()
        do {
            return try storage.read { transaction in try WorldReader(transaction: transaction).read() }
        } catch {
            throw refused(error)
        }
    }
    
    /// Takes the write lock, reads the world under it, and holds it while `body` makes a batch against that world. The
    /// batch is written before the lock is let go; a body that throws writes nothing.
    func write<Result>(_ body: (World) throws -> (batch: AcceptedBatch, result: Result)) throws -> Result {
        let storage = try storage()
        var isRead = false
        do {
            return try storage.write { transaction in
                let world = try WorldReader(transaction: transaction).read()
                isRead = true
                let (batch, result) = try body(world)
                try WorldWriter(transaction: transaction).write(batch, over: world)
                
                return result
            }
        } catch {
            throw isRead ? stopped(error) : refused(error)
        }
    }
    
    // MARK: - Private
    /// The database of a bundle that is a folder and holds a file for it.
    private func storage() throws -> SQLiteStorage {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isFolder),
            isFolder.boolValue
        else {
            throw WorldError.notFolder
        }
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), !isFolder.boolValue else {
            throw refusal(field: "", problem: .form)
        }
        
        return SQLiteStorage(path: path)
    }
    
    /// What an error of the database says of a world until it is read: that it is none, or that another command holds
    /// its write lock.
    private func refused(_ error: any Error) -> any Error {
        switch error as? DatabaseError {
        case .notDatabase:
            return refusal(field: "", problem: .form)
            
        case .busy:
            return refusal(field: nil, problem: .locked)
            
        default:
            return stopped(error)
        }
    }
    
    /// An error of the database that says nothing of the world stops the command.
    private func stopped(_ error: any Error) -> any Error {
        guard let error = error as? DatabaseError else { return error }
        
        return WorldError.database(message: error.message)
    }
    
    private func refusal(field: String?, problem: ShapeProblem) -> PhaseRefusal<ShapeReason> {
        PhaseRefusal(reasons: [ShapeReason(file: "", field: field, problem: problem)])
    }
}
