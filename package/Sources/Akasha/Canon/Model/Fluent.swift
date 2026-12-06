//
//  Fluent.swift
//  Akasha
//

/// A fluent (AKASHA-5, Fluents), by which one of `attribute` and `relation` it holds.
enum Fluent: Equatable {
    // MARK: - Property
    case attribute(entity: String, key: String, value: JSONValue)
    /// `entity` is `relation` of `counterpart`, the fluent's `a` and `b`, with `value` where it has one.
    case relation(entity: String, relation: String, counterpart: String, value: JSONValue?)
    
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
    
    /// The fluent as AKASHA-5 writes it.
    var json: JSONValue {
        let value = self.value.map { [JSONMember(name: "value", value: $0)] } ?? []
        let fields = JSONValue.object(JSONObject(distinct: key.members + value))
        
        return .object(JSONObject(distinct: [JSONMember(name: key.name, value: fields)]))
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        
        let held = object.held(among: ["attribute", "relation"])
        guard held.count == 1 else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let fluent = held == ["attribute"]
            ? Fluent(attributeOf: reader.object(object.field("attribute")), reader: reader)
            : Fluent(relationOf: reader.object(object.field("relation")), reader: reader)
        object.close(in: reader)
        guard reader.problemCount == start, let fluent else { return nil }
        
        self = fluent
    }
    
    private init?(attributeOf object: FieldObject?, reader: FormReader) {
        guard var object else { return nil }
        
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let key = reader.string(object.required("key", in: reader))
        let value = object.required("value", in: reader)?.value
        object.close(in: reader)
        guard let entity, let key, let value else { return nil }
        
        self = .attribute(entity: entity, key: key, value: value)
    }
    
    private init?(relationOf object: FieldObject?, reader: FormReader) {
        guard var object else { return nil }
        
        let entity = reader.id(object.required("a", in: reader), of: .entity)
        let relation = reader.string(object.required("relation", in: reader))
        let counterpart = reader.id(object.required("b", in: reader), of: .entity)
        let value = reader.value(object.field("value"))
        object.close(in: reader)
        guard let entity, let relation, let counterpart else { return nil }
        
        self = .relation(entity: entity, relation: relation, counterpart: counterpart, value: value)
    }
    
    // MARK: - Public
    // MARK: - Private
}
