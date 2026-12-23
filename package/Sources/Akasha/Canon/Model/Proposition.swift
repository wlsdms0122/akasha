//
//  Proposition.swift
//  Akasha
//

/// A proposition, by which one of its keys it holds, `says`, `believes` and `exists` among them.
indirect enum Proposition: Equatable {
    // MARK: - Property
    private static let keys = [
        "did", "says", "knows", "believes", "located", "exists", "age", "lived", "elapsed", "precedes", "when",
        "fluent", "not", "in", "text"
    ]
    
    case did(entity: String?, stage: String?, event: String, role: String?)
    case says(entity: String, stage: String?, that: Proposition, event: String)
    /// Without `entity`, some entity but those of `except`.
    case knows(entity: String?, stage: String?, knowledge: Knowledge, at: Moment, except: [String]?)
    case believes(entity: String?, stage: String?, that: Proposition, at: Moment, except: [String]?)
    case located(entity: String, stage: String?, place: String, at: Moment)
    case exists(entity: String, stage: String?, at: Moment)
    case age(entity: String, stage: String?, value: Int, at: Moment, calendar: String?)
    case lived(entity: String, stage: String?, from: Anchor, to: Anchor, value: SpanRange)
    case elapsed(from: Anchor, to: Anchor, value: SpanRange)
    /// The event `a` ends no later than the event `b` starts.
    case precedes(earlier: String, later: String)
    case when(point: Anchor, time: Time)
    case fluent(Fluent, stage: String?, at: Moment)
    case not(Proposition)
    /// `{"in": <branch id>, "holds": <proposition>}`.
    case holdsIn(branch: String, proposition: Proposition)
    case text(String, truth: Bool?)
    
    /// The entity its reference without `stage` means a stage of at each instant of a window, where its value may turn
    /// on which one; `nil` for `exists`, which any stage that holds the instant makes `true`.
    var windowEntity: String? {
        switch self {
        case let .knows(entity, nil, _, at, _) where at.isWindow:
            return entity
            
        case let .believes(entity, nil, _, at, _) where at.isWindow:
            return entity
            
        case let .located(entity, nil, _, at) where at.isWindow:
            return entity
            
        case let .age(entity, nil, _, at, _) where at.isWindow:
            return entity
            
        case let .fluent(fluent, nil, at) where at.isWindow:
            return fluent.entity
            
        default:
            return nil
        }
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        
        let held = object.held(among: Proposition.keys)
        guard held.count == 1, let key = held.first else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let proposition: Proposition?
        switch key {
        case "fluent":
            proposition = Proposition(fluentOf: &object, reader: reader)
            
        case "not":
            proposition = Proposition(object.field("not"), reader: reader).map { .not($0) }
            
        case "in":
            proposition = Proposition(branchOf: &object, reader: reader)
            
        case "text":
            proposition = Proposition(textOf: &object, reader: reader)
            
        default:
            proposition = Proposition(form: key, of: reader.object(object.field(key)), reader: reader)
        }
        object.close(in: reader)
        guard reader.problemCount == start, let proposition else { return nil }
        
        self = proposition
        if case .age = proposition {
            reader.add(.age(at: field.pointer))
        }
    }
    
    /// The proposition of the form `key` names, from the object under `key`. A value built here may still be
    /// refused: the caller holds it to the problems the reader gathered.
    private init?(form key: String, of object: FieldObject?, reader: FormReader) {
        guard var object else { return nil }
        defer { object.close(in: reader) }
        
        let proposition: Proposition?
        switch key {
        case "did":
            proposition = Proposition(did: &object, reader: reader)
            
        case "says":
            proposition = Proposition(says: &object, reader: reader)
            
        case "knows", "believes":
            proposition = Proposition(knowing: key, of: &object, reader: reader)
            
        case "located":
            proposition = Proposition(located: &object, reader: reader)
            
        case "exists":
            proposition = Proposition(exists: &object, reader: reader)
            
        case "age":
            proposition = Proposition(age: &object, reader: reader)
            
        case "lived":
            proposition = Proposition(lived: &object, reader: reader)
            
        case "elapsed":
            proposition = Proposition(elapsed: &object, reader: reader)
            
        case "precedes":
            proposition = Proposition(precedes: &object, reader: reader)
            
        default:
            proposition = Proposition(when: &object, reader: reader)
        }
        guard let proposition else { return nil }
        
        self = proposition
    }
    
    private init?(fluentOf object: inout FieldObject, reader: FormReader) {
        let fluent = Fluent(object.field("fluent"), reader: reader)
        let stage = reader.stage(object.field("stage"), of: fluent?.entity)
        let at = Moment(object.required("at", in: reader), reader: reader)
        guard let fluent, let at else { return nil }
        
        self = .fluent(fluent, stage: stage, at: at)
    }
    
    private init?(branchOf object: inout FieldObject, reader: FormReader) {
        let branch = reader.id(object.field("in"), of: .branch)
        let proposition = Proposition(object.required("holds", in: reader), reader: reader)
        guard let branch, let proposition else { return nil }
        
        self = .holdsIn(branch: branch, proposition: proposition)
    }
    
    private init?(textOf object: inout FieldObject, reader: FormReader) {
        let text = reader.string(object.field("text"))
        let truth = reader.boolean(object.field("truth"))
        guard let text else { return nil }
        
        self = .text(text, truth: truth)
    }
    
    private init?(did object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.field("entity"), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let event = reader.id(object.required("event", in: reader), of: .event)
        let role = reader.string(object.field("role"))
        // Not of its form: a `did` with `stage` or `role` and no `entity`.
        if !object.holds("entity"), object.holds("stage") || object.holds("role") {
            reader.report(.form, at: object.pointer)
        }
        guard let event else { return nil }
        
        self = .did(entity: entity, stage: stage, event: event, role: role)
    }
    
    private init?(says object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let that = Proposition(object.required("that", in: reader), reader: reader)
        let event = reader.id(object.required("event", in: reader), of: .event)
        guard let entity, let that, let event else { return nil }
        
        self = .says(entity: entity, stage: stage, that: that, event: event)
    }
    
    /// A `knows` or a `believes`, which differ in what is known or believed alone.
    private init?(knowing key: String, of object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.field("entity"), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let knowledge = key == "knows" ? Knowledge(&object, eventName: "event", reader: reader) : nil
        let that = key == "believes" ? Proposition(object.required("that", in: reader), reader: reader) : nil
        let at = Moment(object.required("at", in: reader), reader: reader)
        let except = reader.ids(object.field("except"), of: .entity)
        // Not of its form: one with `entity` and `except`, or with `stage` and no `entity`.
        let hasEntity = object.holds("entity")
        if hasEntity && object.holds("except") || !hasEntity && object.holds("stage") {
            reader.report(.form, at: object.pointer)
        }
        guard let at else { return nil }
        
        if let knowledge {
            self = .knows(entity: entity, stage: stage, knowledge: knowledge, at: at, except: except)
        } else if let that {
            self = .believes(entity: entity, stage: stage, that: that, at: at, except: except)
        } else {
            return nil
        }
    }
    
    private init?(located object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let place = reader.id(object.required("place", in: reader), of: .place)
        let at = Moment(object.required("at", in: reader), reader: reader)
        guard let entity, let place, let at else { return nil }
        
        self = .located(entity: entity, stage: stage, place: place, at: at)
    }
    
    private init?(exists object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let at = Moment(object.required("at", in: reader), reader: reader)
        guard let entity, let at else { return nil }
        
        self = .exists(entity: entity, stage: stage, at: at)
    }
    
    private init?(age object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let value = reader.integer(object.required("value", in: reader))
        let at = Moment(object.required("at", in: reader), reader: reader)
        let calendar = reader.id(object.field("calendar"), of: .calendar)
        guard let entity, let value, let at else { return nil }
        
        self = .age(entity: entity, stage: stage, value: value, at: at, calendar: calendar)
    }
    
    private init?(lived object: inout FieldObject, reader: FormReader) {
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let from = Anchor(object.required("from", in: reader), bareIdPoint: .start, reader: reader)
        let to = Anchor(object.required("to", in: reader), bareIdPoint: .start, reader: reader)
        let value = SpanRange(object.required("value", in: reader), reader: reader)
        guard let entity, let from, let to, let value else { return nil }
        
        self = .lived(entity: entity, stage: stage, from: from, to: to, value: value)
    }
    
    private init?(elapsed object: inout FieldObject, reader: FormReader) {
        let from = Anchor(object.required("from", in: reader), bareIdPoint: .start, reader: reader)
        let to = Anchor(object.required("to", in: reader), bareIdPoint: .start, reader: reader)
        let value = SpanRange(object.required("value", in: reader), reader: reader)
        guard let from, let to, let value else { return nil }
        
        self = .elapsed(from: from, to: to, value: value)
    }
    
    private init?(precedes object: inout FieldObject, reader: FormReader) {
        let earlier = reader.id(object.required("a", in: reader), of: .event)
        let later = reader.id(object.required("b", in: reader), of: .event)
        guard let earlier, let later else { return nil }
        
        self = .precedes(earlier: earlier, later: later)
    }
    
    private init?(when object: inout FieldObject, reader: FormReader) {
        let point = Anchor(object.required("point", in: reader), bareIdPoint: .start, reader: reader)
        let time = Time(object.required("time", in: reader), reader: reader)
        guard let point, let time else { return nil }
        
        self = .when(point: point, time: time)
    }
    
    // MARK: - Public
    // MARK: - Private
}
