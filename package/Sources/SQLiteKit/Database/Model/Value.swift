//
//  Value.swift
//  SQLiteKit
//

/// A value by its SQLite storage class. Text is kept as its bytes, which SQLite does not hold to UTF-8.
public enum Value: Equatable, Sendable {
    // MARK: - Property
    case null
    case integer(Int64)
    case real(Double)
    case text([UInt8])
    case blob([UInt8])
    
    /// The text, `nil` where the value is not text or its bytes are not UTF-8.
    public var string: String? {
        guard case let .text(bytes) = self else { return nil }
        
        return String(validating: bytes, as: UTF8.self)
    }
    
    // MARK: - Initializer
    public init(_ text: String) {
        self = .text(Array(text.utf8))
    }
    
    // MARK: - Public
    // MARK: - Private
}
