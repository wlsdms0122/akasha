//
//  JSONValue.swift
//  Akasha
//

enum JSONValue: Equatable {
    // MARK: - Property
    case null
    case bool(Bool)
    case number(JSONNumber)
    case string(String)
    case array([JSONValue])
    case object(JSONObject)
    
    // MARK: - Initializer
    // MARK: - Lifecycle
    static func == (lhs: JSONValue, rhs: JSONValue) -> Bool {
        switch (lhs, rhs) {
        case (.null, .null):
            return true
            
        case let (.bool(left), .bool(right)):
            return left == right
            
        case let (.number(left), .number(right)):
            return left == right
            
        case let (.string(left), .string(right)):
            // Swift compares strings by canonical equivalence, and two JSON strings are equal by their code points.
            return left.unicodeScalars.elementsEqual(right.unicodeScalars)
            
        case let (.array(left), .array(right)):
            return left == right
            
        case let (.object(left), .object(right)):
            return left == right
            
        default:
            return false
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
