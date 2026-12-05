//
//  CalendarAge.swift
//  Akasha
//

/// How ages counted on a calendar are taken: from and to the start of a granule of `unit`, the first granule counting
/// as `first` (AKASHA-3, The calendar record).
struct CalendarAge: Equatable {
    // MARK: - Property
    let unit: String
    let first: Int
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let unit = reader.string(object.required("unit", in: reader))
        let first = reader.integer(object.field("first")) ?? 0
        object.close(in: reader)
        guard reader.problemCount == start, let unit else { return nil }
        
        self.unit = unit
        self.first = first
    }
    
    // MARK: - Public
    // MARK: - Private
}
