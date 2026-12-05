//
//  Fluent.swift
//  Akasha
//

/// A fluent (AKASHA-5, Fluents), by which one of `attribute` and `relation` it holds.
enum Fluent: Equatable {
    // MARK: - Property
    case attribute(entity: String, key: String, value: JSONValue)
    /// `entity` is `relation` of `counterpart`, the fluent's `a` and `b`.
    case relation(entity: String, relation: String, counterpart: String)
    
    /// The entity whose stage a `stage` beside the fluent names: an attribute's `entity`, a relation's `a`.
    var entity: String {
        switch self {
        case let .attribute(entity, _, _):
            return entity
            
        case let .relation(entity, _, _):
            return entity
        }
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
        object.close(in: reader)
        guard let entity, let relation, let counterpart else { return nil }
        
        self = .relation(entity: entity, relation: relation, counterpart: counterpart)
    }
    
    // MARK: - Public
    // MARK: - Private
}
