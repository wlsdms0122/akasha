//
//  CalendarEra.swift
//  Akasha
//

/// An era: it counts the calendar's first unit from the point its `start` places (AKASHA-3, The calendar record).
struct CalendarEra: Equatable {
    // MARK: - Property
    let name: String
    let start: Time
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let problemStart = reader.problemCount
        let name = reader.string(object.required("name", in: reader))
        // No partial date, as `CalendarValue.date` gives.
        let start = Time(object.required("start", in: reader), reader: reader, isPartialDateAllowed: false)
        object.close(in: reader)
        guard reader.problemCount == problemStart, let name, let start else { return nil }
        
        self.name = name
        self.start = start
    }
    
    // MARK: - Public
    // MARK: - Private
}
