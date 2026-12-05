//
//  Effect.swift
//  Akasha
//

/// An effect of an event (AKASHA-5, Effects), by its `kind`. Its `entity`, and a `relation` effect's `a`, is a
/// reference to a stage of the entity, which `stage` may name.
indirect enum Effect: Equatable {
    // MARK: - Property
    private static let kinds = ["exists", "attribute", "relation", "location", "learns", "says", "believes"]
    
    case exists(entity: String, change: StageChange)
    case attribute(entity: String, stage: String?, key: String, value: JSONValue)
    /// `entity` is `relation` of `counterpart`, the effect's `a` and `b`; with `ends` it stops being so.
    case relation(entity: String, stage: String?, relation: String, counterpart: String, ends: Bool)
    /// `way` and `means`, at most one of them.
    case location(entity: String, stage: String?, place: String, way: String?, means: String?)
    /// `from` and `ends`, at most one of them; `way` only without `ends`.
    case learns(entity: String, stage: String?, learning: Learning, from: EntityReference?, way: String?, ends: Bool)
    case says(entity: String, stage: String?, to: [EntityReference]?, claim: Proposition)
    case believes(entity: String, stage: String?, claim: Proposition, ends: Bool)
    
    // MARK: - Initializer
    /// `branches`, those of its event, which a later start's `from` is held to (AKASHA-9, Stages across branches).
    init?(_ field: Field, branches: [String]?, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        guard case let .string(kind) = object.field("kind")?.value, Effect.kinds.contains(kind) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let entityName = kind == "relation" ? "a" : "entity"
        let entity = reader.id(object.required(entityName, in: reader), of: .entity)
        let effect: Effect?
        if kind == "exists" {
            let change = StageChange(&object, entity: entity, branches: branches, reader: reader)
            effect = entity.flatMap { entity in change.map { .exists(entity: entity, change: $0) } }
        } else {
            let stage = reader.stage(object.field("stage"), of: entity)
            effect = Effect(kind: kind, entity: entity, stage: stage, of: &object, reader: reader)
        }
        object.close(in: reader)
        guard reader.problemCount == start, let effect else { return nil }
        
        self = effect
    }
    
    private init?(kind: String, entity: String?, stage: String?, of object: inout FieldObject, reader: FormReader) {
        switch kind {
        case "attribute":
            let key = reader.string(object.required("key", in: reader))
            let value = object.required("value", in: reader)?.value
            guard let entity, let key, let value else { return nil }
            
            self = .attribute(entity: entity, stage: stage, key: key, value: value)
            
        case "relation":
            let relation = reader.string(object.required("relation", in: reader))
            let counterpart = reader.id(object.required("b", in: reader), of: .entity)
            let ends = reader.flag(object.field("ends"), holding: true)
            guard let entity, let relation, let counterpart else { return nil }
            
            self = .relation(entity: entity, stage: stage, relation: relation, counterpart: counterpart, ends: ends)
            
        case "location":
            let place = reader.id(object.required("place", in: reader), of: .place)
            let way = reader.string(object.field("way"))
            let means = reader.string(object.field("means"))
            if object.holds("way"), object.holds("means") {
                reader.report(.form, at: object.pointer)
            }
            guard let entity, let place else { return nil }
            
            self = .location(entity: entity, stage: stage, place: place, way: way, means: means)
            
        case "learns":
            let learning = Learning(&object, reader: reader)
            let from = object.field("from").flatMap { EntityReference($0, reader: reader) }
            let way = reader.string(object.field("way"))
            let ends = reader.flag(object.field("ends"), holding: true)
            if object.holds("ends"), object.holds("from") || object.holds("way") {
                reader.report(.form, at: object.pointer)
            }
            guard let entity, let learning else { return nil }
            
            self = .learns(entity: entity, stage: stage, learning: learning, from: from, way: way, ends: ends)
            
        case "says":
            let to = reader.array(object.field("to"))?.compactMap { EntityReference($0, reader: reader) }
            let claim = Proposition(object.required("claim", in: reader), reader: reader)
            guard let entity, let claim else { return nil }
            
            self = .says(entity: entity, stage: stage, to: to, claim: claim)
            
        default:
            let claim = Proposition(object.required("claim", in: reader), reader: reader)
            let ends = reader.flag(object.field("ends"), holding: true)
            guard let entity, let claim else { return nil }
            
            self = .believes(entity: entity, stage: stage, claim: claim, ends: ends)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
