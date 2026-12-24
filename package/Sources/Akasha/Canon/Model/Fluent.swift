//
//  Fluent.swift
//  Akasha
//

/// A fluent, by which one of `attribute` and `relation` it holds.
enum Fluent: Equatable {
    // MARK: - Property
    case attribute(entity: String, key: CodePointString, value: JSONValue)
    /// `entity` is `relation` of `counterpart`, the fluent's `a` and `b`, with `value` where it has one.
    case relation(entity: String, relation: CodePointString, counterpart: String, value: JSONValue?)
    
    /// The entity whose stage a `stage` beside the fluent names: an attribute's `entity`, a relation's `a`.
    var entity: String {
        switch self {
        case let .attribute(entity, _, _):
            return entity
            
        case let .relation(entity, _, _, _):
            return entity
        }
    }
    
    /// Its fields but `value`, which it shares with the fluents of which at most one holds at a time.
    var key: FluentKey {
        switch self {
        case let .attribute(entity, key, _):
            return .attribute(entity: entity, key: key)
            
        case let .relation(entity, relation, counterpart, _):
            return .relation(entity: entity, relation: relation, counterpart: counterpart)
        }
    }
    
    /// What tells it apart among the fluents of its key; `nil` for a relation without `value`.
    var value: JSONValue? {
        switch self {
        case let .attribute(_, _, value):
            return value
            
        case let .relation(_, _, _, value):
            return value
        }
    }
    
    /// The fluent as JSON.
    var json: JSONValue {
        let value = self.value.map { [JSONMember(name: "value", value: $0)] } ?? []
        
        return .object(JSONObject(distinct: [JSONMember(name: "kind", value: .string(key.kind))] + key.members + value))
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        guard case let .string(kind) = object.field("kind")?.value, ["attribute", "relation"].contains(kind) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let fluent = kind == "attribute"
            ? Fluent(attributeOf: &object, reader: reader)
            : Fluent(relationOf: &object, reader: reader)
        object.close(in: reader)
        guard reader.problemCount == start, let fluent else { return nil }
        
        self = fluent
    }
    
    private init?(attributeOf object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let key = reader.codePoints(object.required("key", in: reader))
        let value = object.required("value", in: reader)?.value
        guard let entity, let key, let value else { return nil }
        
        self = .attribute(entity: entity, key: key, value: value)
    }
    
    private init?(relationOf object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("a", in: reader), of: .entity)
        let relation = reader.codePoints(object.required("relation", in: reader))
        let counterpart = reader.id(object.required("b", in: reader), of: .entity)
        let value = reader.value(object.field("value"))
        guard let entity, let relation, let counterpart else { return nil }
        
        self = .relation(entity: entity, relation: relation, counterpart: counterpart, value: value)
    }
    
    // MARK: - Public
    // MARK: - Private
}
