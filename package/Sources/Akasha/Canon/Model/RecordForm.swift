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
    /// A record whose `type` is not a string has its reason from the batch applier already.
    init?(_ record: Record, reader: FormReader) {
        guard let type = record.type else { return nil }
        
        var object = FieldObject(object: record.object, pointer: JSONPointer())
        _ = object.field("type")
        _ = object.field("id")
        let start = reader.problemCount
        guard let recordType = RecordType(rawValue: type) else {
            reader.report(.form, at: JSONPointer())
            return nil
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
    // MARK: - Private
}
