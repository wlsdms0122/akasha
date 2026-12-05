//
//  CalendarBase.swift
//  Akasha
//

/// Another calendar's `base`: one granule of its last unit lasts `count` granules of `unit` of `calendar` (AKASHA-3,
/// Other calendars).
struct CalendarBase: Equatable {
    // MARK: - Property
    let calendar: String
    let unit: String
    let count: Int
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let calendar = reader.id(object.required("calendar", in: reader), of: .calendar)
        let unit = reader.string(object.required("unit", in: reader))
        let count = reader.positiveInteger(object.required("count", in: reader))
        object.close(in: reader)
        guard reader.problemCount == start, let calendar, let unit, let count else { return nil }
        
        self.calendar = calendar
        self.unit = unit
        self.count = count
    }
    
    // MARK: - Public
    // MARK: - Private
}
