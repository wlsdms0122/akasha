//
//  EntityRelation.swift
//  Akasha
//

/// An entry of an entity's `relations`: the entity is `relation` of `counterpart`, the entry's `b`, with `value` where
/// it has one, before any event changes it (AKASHA-5, Entities).
struct EntityRelation: Equatable {
    // MARK: - Property
    let relation: String
    let counterpart: String
    let value: JSONValue?
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let relation = reader.string(object.required("relation", in: reader))
        let counterpart = reader.id(object.required("b", in: reader), of: .entity)
        let value = reader.value(object.field("value"))
        object.close(in: reader)
        guard let relation, let counterpart else { return nil }
        
        self.relation = relation
        self.counterpart = counterpart
        self.value = value
    }
    
    // MARK: - Public
    // MARK: - Private
}
