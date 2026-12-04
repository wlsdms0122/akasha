//
//  DatabaseError.swift
//  Akasha
//

import SQLite3

enum DatabaseError: Error, Equatable {
    // MARK: - Property
    case busy
    case notDatabase
    case failure(code: Int32, message: String)
    
    // MARK: - Initializer
    init(code: Int32, message: String) {
        switch code & 0xFF {
        case SQLITE_BUSY:
            self = .busy
            
        // A file that is not of the SQLite file format, or whose pages are not, both say the file is not a database.
        case SQLITE_NOTADB, SQLITE_CORRUPT:
            self = .notDatabase
            
        default:
            self = .failure(code: code, message: message)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
