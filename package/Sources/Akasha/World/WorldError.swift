//
//  WorldError.swift
//  Akasha
//

enum WorldError: Error, Equatable {
    // MARK: - Property
    /// The bundle or the export to make already exists.
    case exists
    /// The bundle or the export to read is not a folder.
    case notFolder
    /// A record's id that an export cannot name a file after.
    case notFileName
    /// The world's database cannot be read or written, for what SQLite says.
    case database(message: String)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
