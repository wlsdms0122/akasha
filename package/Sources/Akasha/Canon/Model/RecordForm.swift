//
//  RecordForm.swift
//  Akasha
//

// A record read into the form its `type` names (AKASHA-1, Validation).
enum RecordForm: Equatable {
    // MARK: - Property
    case entity(Entity)
    case event(Event)
    case statement(Statement)
    case route(Route)
    case rule(Rule)
    case open(OpenQuestion)
    case branch(Branch)
    // Calendars (AKASHA-3) and recurrences (AKASHA-5) are known types whose forms are not read yet: they hold no
    // value and pass the shape stage whatever they hold.
    case calendar
    case recurrence
    
    // MARK: - Initializer
    // A record whose `type` is not a string has its reason from the batch applier already.
    init?(_ record: Record, reader: FormReader) {
        guard let type = record.type else { return nil }
        
        var object = FieldObject(object: record.object, pointer: JSONPointer())
        _ = object.field("type")
        _ = object.field("id")
        let start = reader.problemCount
        let form: RecordForm?
        switch type {
        case "entity":
            form = Entity(&object, reader: reader).map { .entity($0) }
            
        case "event":
            form = Event(&object, reader: reader).map { .event($0) }
            
        case "statement":
            form = Statement(&object, reader: reader).map { .statement($0) }
            
        case "route":
            form = Route(&object, reader: reader).map { .route($0) }
            
        case "rule":
            form = Rule(&object, reader: reader).map { .rule($0) }
            
        case "open":
            form = OpenQuestion(&object, reader: reader).map { .open($0) }
            
        case "branch":
            form = Branch(&object, reader: reader).map { .branch($0) }
            
        case "calendar":
            self = .calendar
            return
            
        case "recurrence":
            self = .recurrence
            return
            
        default:
            reader.report(.form, at: JSONPointer())
            return nil
        }
        object.close(in: reader)
        guard reader.problemCount == start, let form else { return nil }
        
        self = form
    }
    
    // MARK: - Public
    // MARK: - Private
}
