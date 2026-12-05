//
//  ReasonBranch.swift
//  Akasha
//

/// A shape reason's `branch`, written only in a world with branches (AKASHA-1, Refusals; AKASHA-9, Checking).
enum ReasonBranch: Equatable {
    // MARK: - Property
    case unwritten
    case none
    case named(String)
    
    var value: JSONValue? {
        switch self {
        case .unwritten:
            return nil
            
        case .none:
            return .null
            
        case let .named(branch):
            return .string(branch)
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
