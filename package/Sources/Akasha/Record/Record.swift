//
//  Record.swift
//  Akasha
//

struct Record: Equatable {
    // MARK: - Property
    let id: String
    let object: JSONObject
    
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
