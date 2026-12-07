//
//  CanonRecord.swift
//  Akasha
//

/// A record of the canon: its id, its form, every id it refers to, and its object as written, which a time refusal
/// quotes.
struct CanonRecord: Equatable {
    // MARK: - Property
    let id: String
    let form: RecordForm
    let references: [Reference]
    /// Its dates, spans and time forms, which their calendars hold once every record is read.
    let calendarValues: [CalendarValue]
    let object: JSONObject
    
    /// Its `type`, as written.
    var type: String? {
        guard case let .string(type)? = object["type"] else { return nil }
        
        return type
    }
    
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
    
    var route: Route? {
        guard case let .route(route) = form else { return nil }
        
        return route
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
    /// Whether it holds in `branch`: an event, a statement, a recurrence or a route in the branches it names, every
    /// other record in every branch. `nil` is the one branch of a world without branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        if let event {
            return event.holds(in: branch)
        }
        if let statement {
            return statement.holds(in: branch)
        }
        if let recurrence {
            return recurrence.holds(in: branch)
        }
        if let route {
            return route.holds(in: branch)
        }
        
        return true
    }
    
    // MARK: - Private
}
