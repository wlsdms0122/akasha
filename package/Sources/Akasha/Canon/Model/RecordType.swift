//
//  RecordType.swift
//  Akasha
//

/// A record's `type`: the record types the reader knows, in the order help lists them.
enum RecordType: String, CaseIterable {
    // MARK: - Property
    case calendar
    case entity
    case event
    case route
    case statement
    case recurrence
    case rule
    case question
    case branch
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
