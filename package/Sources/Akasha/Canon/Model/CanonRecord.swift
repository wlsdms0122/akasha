//
//  CanonRecord.swift
//  Akasha
//

// A record of the canon: its id, its form, and every id it refers to.
struct CanonRecord: Equatable {
    // MARK: - Property
    let id: String
    let form: RecordForm
    let references: [Reference]
    // Its dates, spans and time forms, which their calendars hold once every record is read.
    let calendarValues: [CalendarValue]
    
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
    
    var recurrence: Recurrence? {
        guard case let .recurrence(recurrence) = form else { return nil }
        
        return recurrence
    }
    
    // MARK: - Initializer
    init(id: String, form: RecordForm, references: [Reference], calendarValues: [CalendarValue]) {
        self.id = id
        self.form = form
        self.references = references
        self.calendarValues = calendarValues
    }
    
    // MARK: - Public
    // MARK: - Private
}
