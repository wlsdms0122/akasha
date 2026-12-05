//
//  CalendarUnit.swift
//  Akasha
//

/// A unit of a calendar's chain (AKASHA-3, The calendar record).
struct CalendarUnit: Equatable {
    // MARK: - Property
    let name: String
    /// `nil` on the first unit, which nothing holds.
    let per: UnitCount?
    /// The number of the first of this unit inside its parent.
    let first: Int
    
    // MARK: - Initializer
    /// `per` is absent on the first unit, so there it is `extra`, and required on every other.
    init?(_ field: Field, isFirst: Bool, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let name = reader.string(object.required("name", in: reader))
        let per = isFirst ? nil : UnitCount(object.required("per", in: reader), reader: reader)
        let first = reader.integer(object.field("first")) ?? 1
        object.close(in: reader)
        guard reader.problemCount == start, let name else { return nil }
        
        self.name = name
        self.per = per
        self.first = first
    }
    
    // MARK: - Public
    // MARK: - Private
}
