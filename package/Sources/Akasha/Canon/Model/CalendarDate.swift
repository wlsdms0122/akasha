//
//  CalendarDate.swift
//  Akasha
//

// A date, whole or partial (AKASHA-3), held in its JSON form until its calendar reads it.
struct CalendarDate: Equatable {
    // MARK: - Property
    let object: JSONObject
    
    // Of the reference calendar where `nil`.
    var calendar: String? {
        guard case let .string(calendar) = object["calendar"] else { return nil }
        
        return calendar
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let object = reader.calendarObject(field, era: true) else { return nil }
        
        self.object = object
    }
    
    // MARK: - Public
    // MARK: - Private
}
