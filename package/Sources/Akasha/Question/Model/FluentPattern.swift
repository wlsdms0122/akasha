//
//  FluentPattern.swift
//  Akasha
//

/// A fluent pattern: a fluent with any of its fields but `kind` left out, which matches every fluent of its kind that
/// has the values it gives.
enum FluentPattern: Equatable {
    // MARK: - Property
    case attribute(entity: String?, key: CodePointString?, value: JSONValue?)
    case relation(entity: String?, relation: CodePointString?, counterpart: String?, value: JSONValue?)
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        
        guard case let .string(kind) = object.field("kind")?.value, ["attribute", "relation"].contains(kind) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let pattern = kind == "attribute"
            ? FluentPattern(attributeOf: &object, reader: reader)
            : FluentPattern(relationOf: &object, reader: reader)
        object.close(in: reader)
        guard reader.problemCount == start, let pattern else { return nil }
        
        self = pattern
    }
    
    private init?(attributeOf object: inout FieldObject, reader: FormReader) {
        let entityField = object.field("entity")
        let entity = reader.id(entityField, of: .entity)
        let keyField = object.field("key")
        let key = reader.codePoints(keyField)
        let value = object.field("value")?.value
        guard entityField == nil || entity != nil, keyField == nil || key != nil else { return nil }
        
        self = .attribute(entity: entity, key: key, value: value)
    }
    
    private init?(relationOf object: inout FieldObject, reader: FormReader) {
        let entityField = object.field("a")
        let entity = reader.id(entityField, of: .entity)
        let relationField = object.field("relation")
        let relation = reader.codePoints(relationField)
        let counterpartField = object.field("b")
        let counterpart = reader.id(counterpartField, of: .entity)
        let valueField = object.field("value")
        let value = reader.value(valueField)
        guard
            entityField == nil || entity != nil,
            relationField == nil || relation != nil,
            counterpartField == nil || counterpart != nil,
            valueField == nil || value != nil
        else {
            return nil
        }
        
        self = .relation(entity: entity, relation: relation, counterpart: counterpart, value: value)
    }
    
    // MARK: - Public
    func matches(_ fluent: Fluent) -> Bool {
        switch (self, fluent) {
        case let (.attribute(entity, key, value), .attribute(other, otherKey, otherValue)):
            return (key ?? otherKey) == otherKey && (entity ?? other) == other && (value ?? otherValue) == otherValue
            
        case let (
            .relation(entity, relation, counterpart, value),
            .relation(other, otherRelation, otherCounterpart, otherValue)
        ):
            return (relation ?? otherRelation) == otherRelation
                && (entity ?? other) == other
                && (counterpart ?? otherCounterpart) == otherCounterpart
                && (value == nil || value == otherValue)
            
        default:
            return false
        }
    }
    
    // MARK: - Private
}
