//
//  DatabaseError.swift
//  SQLiteKit
//

import SQLite3

public enum DatabaseError: Error, Equatable {
    // MARK: - Property
    /// Another connection holds the lock.
    case busy(message: String)
    /// The file is not of the SQLite file format, or its pages are not.
    case notDatabase(message: String)
    case failure(code: Int32, message: String)
    
    /// What SQLite says of the error.
    public var message: String {
        switch self {
        case let .busy(message), let .notDatabase(message), let .failure(_, message):
            return message
        }
    }
    
    // MARK: - Initializer
    init(code: Int32, message: String) {
        switch code & 0xFF {
        case SQLITE_BUSY:
            self = .busy(message: message)
            
        case SQLITE_NOTADB, SQLITE_CORRUPT:
            self = .notDatabase(message: message)
            
        default:
            self = .failure(code: code, message: message)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
