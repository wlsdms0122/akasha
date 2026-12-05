//
//  PartList.swift
//  Akasha
//

/// A part list (AKASHA-3): a part's name, an array of them, or `{"calendar": <id>, "part": <either>}`.
struct PartList: Equatable {
    // MARK: - Property
    /// Of the form's calendar where `nil` (AKASHA-8, Time forms).
    let calendar: String?
    let parts: [String]
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        guard case .object = field.value else {
            guard let parts = PartList.parts(field, reader: reader) else { return nil }
            
            self.calendar = nil
            self.parts = parts
            return
        }
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let calendar = reader.id(object.required("calendar", in: reader), of: .calendar)
        let parts = object.required("part", in: reader).flatMap { PartList.parts($0, reader: reader) }
        object.close(in: reader)
        guard reader.problemCount == start, let calendar, let parts else { return nil }
        
        self.calendar = calendar
        self.parts = parts
    }
    
    // MARK: - Public
    /// Its unit, its first part's `of`, where it is of `calendar`'s form: each name names a part, and each part after
    /// the first is of the sub-unit of the one before, which has `from` equal to `to` (AKASHA-3, Instants and
    /// granules). One reason at the list for any of these.
    func unit(in calendar: WorldCalendar, at pointer: JSONPointer, reader: FormReader) -> String? {
        let found = parts.compactMap { calendar.part(named: $0) }
        let isChained = zip(found, found.dropFirst()).allSatisfy { outer, inner in
            guard let subUnit = calendar.subUnit(of: outer.of) else { return false }
            
            return outer.from == outer.to && subUnit.utf8.elementsEqual(inner.of.utf8)
        }
        guard found.count == parts.count, isChained, let first = found.first else {
            reader.report(.form, at: pointer)
            return nil
        }
        
        return first.of
    }
    
    // MARK: - Private
    private static func parts(_ field: Field, reader: FormReader) -> [String]? {
        guard case .array = field.value else { return reader.string(field).map { [$0] } }
        
        return reader.strings(field)
    }
}
