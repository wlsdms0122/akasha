//
//  CalendarCycle.swift
//  Akasha
//

/// A cycle: a unit that repeats beside the chain, such as a week.
struct CalendarCycle: Equatable {
    // MARK: - Property
    let name: String
    /// The chain unit it counts.
    let unit: String
    let per: Int
    /// A date of the cycle's calendar whose unit is `unit`: the first granule of `unit` of one granule of the cycle.
    let start: CalendarDate
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let name = reader.string(object.required("name", in: reader))
        let unit = reader.string(object.required("unit", in: reader))
        let per = reader.positiveInteger(object.required("per", in: reader))
        let date = CalendarDate(object.required("start", in: reader), reader: reader)
        object.close(in: reader)
        if date != nil {
            reader.add(.cycleStart(at: field.pointer.appending("start")))
        }
        guard reader.problemCount == start, let name, let unit, let per, let date else { return nil }
        
        self.name = name
        self.unit = unit
        self.per = per
        self.start = date
    }
    
    // MARK: - Public
    // MARK: - Private
}
