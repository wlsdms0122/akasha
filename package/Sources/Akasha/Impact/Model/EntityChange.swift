//
//  EntityChange.swift
//  Akasha
//

/// The entity ids only the new version of an array of objects with an entity holds, and those only the old one holds.
struct EntityChange: Sendable {
    // MARK: - Property
    /// Each in ascending code point order, each id once.
    let gains: [String]
    let loses: [String]
    
    var members: [JSONMember] {
        [
            JSONMember(name: "gains", value: .array(gains.map { .string($0) })),
            JSONMember(name: "loses", value: .array(loses.map { .string($0) }))
        ]
    }
    
    // MARK: - Initializer
    /// `nil` unless both are arrays of objects each of which has an `entity` that is a string.
    init?(old: JSONValue, new: JSONValue) {
        guard let old = EntityChange.entities(of: old), let new = EntityChange.entities(of: new) else { return nil }
        
        self.gains = EntityChange.ids(of: new, absentFrom: old)
        self.loses = EntityChange.ids(of: old, absentFrom: new)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func entities(of value: JSONValue) -> [String]? {
        guard case let .array(elements) = value else { return nil }
        
        var entities: [String] = []
        for element in elements {
            guard case let .object(object) = element, case let .string(entity) = object["entity"] else { return nil }
            
            entities.append(entity)
        }
        
        return entities
    }
    
    private static func ids(of entities: [String], absentFrom others: [String]) -> [String] {
        var ids: [String] = []
        let sorted = entities.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        for entity in sorted where !others.contains(where: { $0.utf8.elementsEqual(entity.utf8) }) {
            guard !(ids.last?.utf8.elementsEqual(entity.utf8) ?? false) else { continue }
            
            ids.append(entity)
        }
        
        return ids
    }
}
