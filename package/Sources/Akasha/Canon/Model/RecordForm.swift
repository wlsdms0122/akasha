//
//  RecordForm.swift
//  Akasha
//

/// A record read into the form its `type` names.
enum RecordForm: Equatable {
    // MARK: - Property
    case entity(Entity)
    case event(Event)
    case statement(Statement)
    case route(Route)
    case rule(Rule)
    case question(QuestionRecord)
    case branch(Branch)
    case calendar(WorldCalendar)
    case recurrence(Recurrence)
    
    // MARK: - Initializer
    /// A record whose `type` names no form has that one reason, and its `id` and its other fields are not held.
    init?(_ record: JSONObject, reader: FormReader) {
        guard case let .string(type) = record["type"], let recordType = RecordType(rawValue: type) else {
            reader.report(.form, at: JSONPointer())
            return nil
        }
        
        var object = FieldObject(object: record, pointer: JSONPointer())
        _ = object.field("type")
        let start = reader.problemCount
        let id = object.required("id", in: reader)
        if let id, let text = reader.string(id), RecordID(text) == nil {
            reader.report(.form, at: id.pointer)
        }
        
        let form: RecordForm?
        switch recordType {
        case .entity:
            form = Entity(&object, reader: reader).map { .entity($0) }
            
        case .event:
            form = Event(&object, reader: reader).map { .event($0) }
            
        case .statement:
            form = Statement(&object, reader: reader).map { .statement($0) }
            
        case .route:
            form = Route(&object, reader: reader).map { .route($0) }
            
        case .rule:
            form = Rule(&object, reader: reader).map { .rule($0) }
            
        case .question:
            form = QuestionRecord(&object, reader: reader).map { .question($0) }
            
        case .branch:
            form = Branch(&object, reader: reader).map { .branch($0) }
            
        case .calendar:
            form = WorldCalendar(&object, reader: reader).map { .calendar($0) }
            
        case .recurrence:
            form = Recurrence(&object, reader: reader).map { .recurrence($0) }
        }
        object.close(in: reader)
        guard reader.problemCount == start, let form else { return nil }
        
        self = form
    }
    
    // MARK: - Public
    /// The top-level fields Akasha computes nothing from, which are for people: two versions of a record that differ
    /// in these alone leave every history as it was.
    var unreadFields: Set<String> {
        switch self {
        case .entity:
            return Entity.unreadFields
            
        case .event:
            return Event.unreadFields
            
        case .rule:
            return Rule.unreadFields
            
        case .branch:
            return Branch.unreadFields
            
        case .calendar:
            return WorldCalendar.unreadFields
            
        case .recurrence:
            return Recurrence.unreadFields
            
        case .statement, .route, .question:
            return []
        }
    }
    
    // MARK: - Private
}
