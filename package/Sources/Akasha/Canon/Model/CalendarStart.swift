//
//  CalendarStart.swift
//  Akasha
//

/// Another calendar's `start`, the point its first unit's granule numbered `first` begins at: a string or an object
/// with `event` is an anchor, an array or an object with `at`, `after` or `before` a time, any other object a date,
/// whose granule's start it is (AKASHA-3, Other calendars; AKASHA-1, Validation).
enum CalendarStart: Equatable {
    // MARK: - Property
    case anchor(Anchor)
    case time(Time)
    case date(CalendarDate)
    
    // MARK: - Initializer
    /// No partial date, as `CalendarValue.date` gives.
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        
        switch field.value {
        case .string:
            guard let anchor = Anchor(field, bareIdPoint: .start, reader: reader) else { return nil }
            
            self = .anchor(anchor)
            
        case let .object(object) where object["event"] != nil:
            guard let anchor = Anchor(field, bareIdPoint: .start, reader: reader) else { return nil }
            
            self = .anchor(anchor)
            
        case let .object(object) where ["at", "after", "before"].contains(where: { object[$0] != nil }):
            guard let time = Time(field, reader: reader, isPartialDateAllowed: false) else { return nil }
            
            self = .time(time)
            
        case .array:
            guard let time = Time(field, reader: reader, isPartialDateAllowed: false) else { return nil }
            
            self = .time(time)
            
        case .object:
            guard let date = CalendarDate(field, reader: reader) else { return nil }
            
            reader.add(.date(date, at: field.pointer, isPartialAllowed: false))
            self = .date(date)
            
        default:
            reader.report(.form, at: field.pointer)
            return nil
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
