//
//  CanonRecord.swift
//  Akasha
//

// A record of the canon: its id, its form, every id it refers to, and its object as written, which a time refusal
// quotes (AKASHA-1, Refusals).
struct CanonRecord: Equatable {
    // MARK: - Property
    let id: String
    let form: RecordForm
    let references: [Reference]
    // Its dates, spans and time forms, which their calendars hold once every record is read.
    let calendarValues: [CalendarValue]
    let object: JSONObject
    
    var event: Event? {
        guard case let .event(event) = form else { return nil }
        
        return event
    }
    
    var entity: Entity? {
        guard case let .entity(entity) = form else { return nil }
        
        return entity
    }
    
    var calendar: WorldCalendar? {
        guard case let .calendar(calendar) = form else { return nil }
        
        return calendar
    }
    
    var statement: Statement? {
        guard case let .statement(statement) = form else { return nil }
        
        return statement
    }
    
    var recurrence: Recurrence? {
        guard case let .recurrence(recurrence) = form else { return nil }
        
        return recurrence
    }
    
    // MARK: - Initializer
    init(
        id: String,
        form: RecordForm,
        references: [Reference],
        calendarValues: [CalendarValue],
        object: JSONObject
    ) {
        self.id = id
        self.form = form
        self.references = references
        self.calendarValues = calendarValues
        self.object = object
    }
    
    // MARK: - Public
    // MARK: - Private
}
