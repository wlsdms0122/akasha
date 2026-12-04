//
//  JSONMember.swift
//  Akasha
//

struct JSONMember: Equatable, Sendable {
    // MARK: - Property
    let name: String
    let value: JSONValue
    
    // MARK: - Initializer
    init(name: String, value: JSONValue) {
        self.name = name
        self.value = value
    }
    
    // MARK: - Lifecycle
    static func == (lhs: JSONMember, rhs: JSONMember) -> Bool {
        lhs.name.unicodeScalars.elementsEqual(rhs.name.unicodeScalars) && lhs.value == rhs.value
    }
    
    // MARK: - Public
    // MARK: - Private
}
