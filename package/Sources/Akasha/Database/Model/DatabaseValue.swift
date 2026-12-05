//
//  DatabaseValue.swift
//  Akasha
//

enum DatabaseValue: Equatable {
    // MARK: - Property
    /// A value by its SQLite storage class. Text is kept as its bytes, which SQLite does not hold to UTF-8.
    case null
    case integer(Int64)
    case real(Double)
    case text([UInt8])
    case blob([UInt8])
    
    // MARK: - Initializer
    init(_ text: String) {
        self = .text(Array(text.utf8))
    }
    
    // MARK: - Public
    // MARK: - Private
}
