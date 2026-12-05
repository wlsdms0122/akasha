//
//  CalendarPart.swift
//  Akasha
//

/// A part: a named stretch inside every granule of a unit or a cycle, such as a season or a time of day (AKASHA-3,
/// The calendar record).
struct CalendarPart: Equatable {
    // MARK: - Property
    let name: String
    /// The unit or cycle it is a part of.
    let of: String
    /// In the numbering of the sub-unit of `of`.
    let from: Int
    let to: Int
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let name = reader.string(object.required("name", in: reader))
        let of = reader.string(object.required("of", in: reader))
        let from = reader.integer(object.required("from", in: reader))
        let to = reader.integer(object.required("to", in: reader))
        object.close(in: reader)
        guard reader.problemCount == start, let name, let of, let from, let to else { return nil }
        
        self.name = name
        self.of = of
        self.from = from
        self.to = to
    }
    
    // MARK: - Public
    // MARK: - Private
}
