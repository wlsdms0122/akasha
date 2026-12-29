//
//  Effect.swift
//  Akasha
//

/// An effect of an event, by its `kind`. Its `entity`, and a `relation` effect's `a`, is a reference to a stage of the
/// entity, which `stage` may name.
indirect enum Effect: Equatable {
    // MARK: - Property
    private static let kinds = ["exists", "attribute", "relation", "location", "learns", "says", "believes"]
    
    case exists(entity: String, change: StageChange)
    /// `lasts`, the span until its lapse, here and on `relation`, `learns` and `believes` only without `ends`.
    case attribute(entity: String, stage: String?, key: CodePointString, value: JSONValue, lasts: SpanRange?)
    /// `entity` is `relation` of `counterpart`, the effect's `a` and `b`, with `value` where it has one; with `ends` it
    /// stops being so.
    case relation(
        entity: String,
        stage: String?,
        relation: CodePointString,
        counterpart: String,
        value: JSONValue?,
        ends: Bool,
        lasts: SpanRange?
    )
    /// `way` and `means`, at most one of them.
    case location(entity: String, stage: String?, place: String, way: String?, means: CodePointString?)
    /// `from` and `ends`, at most one of them; `way` only without `ends`.
    case learns(
        entity: String,
        stage: String?,
        learning: Learning,
        from: EntityReference?,
        way: String?,
        ends: Bool,
        lasts: SpanRange?
    )
    case says(entity: String, stage: String?, to: [EntityReference]?, claim: Proposition)
    case believes(entity: String, stage: String?, claim: Proposition, ends: Bool, lasts: SpanRange?)
    
    /// Its `entity`, a `relation` effect's `a`.
    var entity: String {
        switch self {
        case let .exists(entity, _), let .attribute(entity, _, _, _, _), let .relation(entity, _, _, _, _, _, _),
            let .location(entity, _, _, _, _), let .learns(entity, _, _, _, _, _, _), let .says(entity, _, _, _),
            let .believes(entity, _, _, _, _):
            return entity
        }
    }
    
    /// The stage named beside its `entity`; `nil` where none is, and for `exists`, whose change names its stage.
    var stage: String? {
        switch self {
        case let .attribute(_, stage, _, _, _), let .relation(_, stage, _, _, _, _, _),
            let .location(_, stage, _, _, _), let .learns(_, stage, _, _, _, _, _), let .says(_, stage, _, _),
            let .believes(_, stage, _, _, _):
            return stage
            
        case .exists:
            return nil
        }
    }
    
    /// Whether it starts or stops knowing or believing.
    var isAttitude: Bool {
        switch self {
        case .learns, .believes:
            return true
            
        case .exists, .attribute, .relation, .location, .says:
            return false
        }
    }
    
    /// The entities it names as the value of one of its own fields or an element of one, not inside its `that`.
    var named: [String] {
        switch self {
        case let .exists(entity, _), let .attribute(entity, _, _, _, _), let .believes(entity, _, _, _, _):
            return [entity]
            
        case let .relation(entity, _, _, counterpart, _, _, _):
            return [entity, counterpart]
            
        case let .location(entity, _, place, _, _):
            return [entity, place]
            
        case let .learns(entity, _, _, from, _, _, _):
            return [entity] + (from.map { [$0.entity] } ?? [])
            
        case let .says(entity, _, to, _):
            return [entity] + (to ?? []).map(\.entity)
        }
    }
    
    /// The references to entities it holds: its `entity`, but of an `exists` effect, and those of its `from` or `to`.
    var referring: [EntityReference] {
        let own = EntityReference(entity: entity, stage: stage)
        switch self {
        case .exists:
            return []
            
        case let .learns(_, _, _, from, _, _, _):
            return [own] + [from].compactMap { $0 }
            
        case let .says(_, _, to, _):
            return [own] + (to ?? [])
            
        case .attribute, .relation, .location, .believes:
            return [own]
        }
    }
    
    /// The span until its lapse, where it holds `lasts`.
    var lasts: SpanRange? {
        switch self {
        case let .attribute(_, _, _, _, lasts), let .relation(_, _, _, _, _, _, lasts),
            let .learns(_, _, _, _, _, _, lasts), let .believes(_, _, _, _, lasts):
            return lasts
            
        default:
            return nil
        }
    }
    
    /// The fluent an `attribute` or `relation` effect names, and whether it starts it: without `ends` it starts it and
    /// stops every other fluent of its key, and with `ends` it stops it alone.
    var change: (fluent: Fluent, isStart: Bool)? {
        switch self {
        case let .attribute(entity, _, key, value, _):
            return (fluent: .attribute(entity: entity, key: key, value: value), isStart: true)
            
        case let .relation(entity, _, relation, counterpart, value, ends, _):
            let fluent = Fluent.relation(entity: entity, relation: relation, counterpart: counterpart, value: value)
            
            return (fluent: fluent, isStart: !ends)
            
        default:
            return nil
        }
    }
    
    /// What it starts or stops at the end of its event, with the value that tells it apart among those of its key, and
    /// whether it starts it: the fluent of an `attribute` or `relation` effect, and knowing or believing of a `learns`
    /// or `believes` effect, the one fluent of its key, so with no value.
    var keyedChange: (key: ChangeKey, value: JSONValue?, isStart: Bool)? {
        switch self {
        case let .learns(entity, _, learning, _, _, ends, _):
            return (key: .knowing(entity: entity, learning: learning), value: nil, isStart: !ends)
            
        case let .believes(entity, _, claim, ends, _):
            return (key: .believing(entity: entity, claim: claim), value: nil, isStart: !ends)
            
        default:
            return change.map { (key: .fluent($0.fluent.key), value: $0.fluent.value, isStart: $0.isStart) }
        }
    }
    
    // MARK: - Initializer
    /// `branches`, those of its event, which a later start's `from` is held to.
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
            let key = reader.codePoints(object.required("key", in: reader))
            let value = object.required("value", in: reader)?.value
            let lasts = SpanRange(object.field("lasts"), reader: reader)
            guard let entity, let key, let value else { return nil }
            
            self = .attribute(entity: entity, stage: stage, key: key, value: value, lasts: lasts)
            
        case "relation":
            let relation = reader.codePoints(object.required("relation", in: reader))
            let counterpart = reader.id(object.required("b", in: reader), of: .entity)
            let value = reader.value(object.field("value"))
            let ends = reader.flag(object.field("ends"), holding: true)
            let lasts = Effect.lasts(of: &object, reader: reader)
            guard let entity, let relation, let counterpart else { return nil }
            
            self = .relation(
                entity: entity,
                stage: stage,
                relation: relation,
                counterpart: counterpart,
                value: value,
                ends: ends,
                lasts: lasts
            )
            
        case "location":
            let place = reader.id(object.required("place", in: reader), of: .place)
            let way = reader.string(object.field("way"))
            let means = reader.codePoints(object.field("means"))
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
            let lasts = SpanRange(object.field("lasts"), reader: reader)
            if object.holds("ends"), object.holds("from") || object.holds("way") || object.holds("lasts") {
                reader.report(.form, at: object.pointer)
            }
            guard let entity, let learning else { return nil }
            
            self = .learns(
                entity: entity,
                stage: stage,
                learning: learning,
                from: from,
                way: way,
                ends: ends,
                lasts: lasts
            )
            
        case "says":
            let to = reader.array(object.field("to"))?.compactMap { EntityReference($0, reader: reader) }
            let claim = Proposition(object.required("that", in: reader), reader: reader)
            guard let entity, let claim else { return nil }
            
            self = .says(entity: entity, stage: stage, to: to, claim: claim)
            
        default:
            let claim = Proposition(object.required("that", in: reader), reader: reader)
            let ends = reader.flag(object.field("ends"), holding: true)
            let lasts = Effect.lasts(of: &object, reader: reader)
            guard let entity, let claim else { return nil }
            
            self = .believes(entity: entity, stage: stage, claim: claim, ends: ends, lasts: lasts)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Its `lasts`, which refuses beside `ends`.
    private static func lasts(of object: inout FieldObject, reader: FormReader) -> SpanRange? {
        let lasts = SpanRange(object.field("lasts"), reader: reader)
        if object.holds("ends"), object.holds("lasts") {
            reader.report(.form, at: object.pointer)
        }
        
        return lasts
    }
}
