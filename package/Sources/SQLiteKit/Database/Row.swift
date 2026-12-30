//
//  Row.swift
//  SQLiteKit
//

/// One row of a result, copied out of the statement that gave it.
public struct Row: Equatable, Sendable {
    // MARK: - Property
    /// In the order the statement selects them.
    public let values: [Value]
    
    private let columns: [String]
    
    // MARK: - Initializer
    init(columns: [String], values: [Value]) {
        self.columns = columns
        self.values = values
    }
    
    // MARK: - Public
    /// The value of the column the statement names `column`, `nil` where it selects none so named.
    public subscript(_ column: String) -> Value? {
        columns.firstIndex(of: column).map { values[$0] }
    }
    
    // MARK: - Private
}
