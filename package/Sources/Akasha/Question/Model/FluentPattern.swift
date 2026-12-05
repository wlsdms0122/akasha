//
//  FluentPattern.swift
//  Akasha
//

/// A fluent pattern (AKASHA-6, Changes): a fluent with any of its fields left out but `key` of an `attribute` and
/// `relation` of a `relation`, which matches every fluent of its form that has the values it gives.
enum FluentPattern: Equatable {
    // MARK: - Property
    case attribute(entity: String?, key: String, value: JSONValue?)
    case relation(entity: String?, relation: String, counterpart: String?)
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        
        let held = object.held(among: ["attribute", "relation"])
        guard held.count == 1 else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let pattern = held == ["attribute"]
            ? FluentPattern(attributeOf: reader.object(object.field("attribute")), reader: reader)
            : FluentPattern(relationOf: reader.object(object.field("relation")), reader: reader)
        object.close(in: reader)
        guard reader.problemCount == start, let pattern else { return nil }
        
        self = pattern
    }
    
    private init?(attributeOf object: FieldObject?, reader: FormReader) {
        guard var object else { return nil }
        
        let entityField = object.field("entity")
        let entity = reader.id(entityField, of: .entity)
        let key = reader.string(object.required("key", in: reader))
        let value = object.field("value")?.value
        object.close(in: reader)
        guard let key, entityField == nil || entity != nil else { return nil }
        
        self = .attribute(entity: entity, key: key, value: value)
    }
    
    private init?(relationOf object: FieldObject?, reader: FormReader) {
        guard var object else { return nil }
        
        let entityField = object.field("a")
        let entity = reader.id(entityField, of: .entity)
        let relation = reader.string(object.required("relation", in: reader))
        let counterpartField = object.field("b")
        let counterpart = reader.id(counterpartField, of: .entity)
        object.close(in: reader)
        guard let relation, entityField == nil || entity != nil, counterpartField == nil || counterpart != nil else {
            return nil
        }
        
        self = .relation(entity: entity, relation: relation, counterpart: counterpart)
    }
    
    // MARK: - Public
    func matches(_ fluent: Fluent) -> Bool {
        switch (self, fluent) {
        case let (.attribute(entity, key, value), .attribute(other, otherKey, otherValue)):
            return key == otherKey && (entity ?? other) == other && (value ?? otherValue) == otherValue
            
        case let (.relation(entity, relation, counterpart), .relation(other, otherRelation, otherCounterpart)):
            return relation == otherRelation
                && (entity ?? other) == other
                && (counterpart ?? otherCounterpart) == otherCounterpart
            
        default:
            return false
        }
    }
    
    // MARK: - Private
}
