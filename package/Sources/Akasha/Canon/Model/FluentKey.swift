//
//  FluentKey.swift
//  Akasha
//

/// What a fluent is of, its fields but `value`: of the fluents of one key, told apart by their value, at most one holds
/// at a time, and an effect that starts one stops the others.
enum FluentKey: Hashable {
    // MARK: - Property
    case attribute(entity: String, key: CodePointString)
    /// `entity` and `counterpart` are the fluent's `a` and `b`.
    case relation(entity: String, relation: CodePointString, counterpart: String)
    
    /// The values its fluents may hold before the records give any: none for an attribute, and for a relation the
    /// value of the fluent written without `value` (`nil`), which a world that never writes `value` reads as whether
    /// the relation holds.
    var values: [JSONValue?] {
        switch self {
        case .attribute:
            return []
            
        case .relation:
            return [nil]
        }
    }
    
    /// The key as JSON: a fluent written without `value`.
    var json: JSONValue {
        .object(JSONObject(distinct: [JSONMember(name: "kind", value: .string(kind))] + members))
    }
    
    /// Its `kind`, which names its form.
    var kind: String {
        switch self {
        case .attribute:
            return "attribute"
            
        case .relation:
            return "relation"
        }
    }
    
    /// Its fields as a fluent writes them.
    var members: [JSONMember] {
        switch self {
        case let .attribute(entity, key):
            return [
                JSONMember(name: "entity", value: .string(entity)),
                JSONMember(name: "key", value: .string(key.text))
            ]
            
        case let .relation(entity, relation, counterpart):
            return [
                JSONMember(name: "a", value: .string(entity)),
                JSONMember(name: "relation", value: .string(relation.text)),
                JSONMember(name: "b", value: .string(counterpart))
            ]
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
