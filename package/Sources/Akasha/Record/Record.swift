//
//  Record.swift
//  Akasha
//

struct Record: Equatable {
    // MARK: - Property
    let id: String
    let object: JSONObject
    
    /// Its discriminator (AKASHA-1, Validation), where it is a string.
    var type: String? {
        guard case let .string(type) = object["type"] else { return nil }
        
        return type
    }
    
    // MARK: - Initializer
    init?(_ object: JSONObject) {
        guard case let .string(id) = object["id"] else { return nil }
        
        self.id = id
        self.object = object
    }
    
    // MARK: - Lifecycle
    static func == (lhs: Record, rhs: Record) -> Bool {
        lhs.object == rhs.object
    }
    
    // MARK: - Public
    // MARK: - Private
}
