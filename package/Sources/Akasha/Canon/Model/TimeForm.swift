//
//  TimeForm.swift
//  Akasha
//

/// One form of a time, named by the first of `at`, `after`, `before` it holds, an `after` or a `before` an offset form
/// with `offset` and a bound at the anchor's point without, and by `part` where it holds none of them.
enum TimeForm: Equatable {
    // MARK: - Property
    case at(CalendarDate, part: PartList?)
    case offset(TimeDirection, anchor: Anchor, offset: SpanRange, isOrdinal: Bool, part: PartList?)
    case bound(TimeDirection, anchor: Anchor)
    case part(PartList)
    
    // MARK: - Initializer
    /// Where `isOrigin`, a part form is not of its form, as its window lies in every granule of its unit.
    init?(_ field: Field, reader: FormReader, isOrigin: Bool) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let form: TimeForm?
        switch object.held(among: ["at", "after", "before"]).first {
        case "at":
            let date = CalendarDate(object.field("at"), reader: reader)
            let part = PartList(object.field("part"), reader: reader)
            form = date.map { .at($0, part: part) }
            
        case let .some(name):
            let direction = TimeDirection(rawValue: name) ?? .after
            let anchor = Anchor(object.field(name), bareIdPoint: direction.anchorPoint, reader: reader)
            form = object.holds("offset")
                ? TimeForm(offsetFrom: anchor, direction, in: &object, reader: reader)
                : anchor.map { .bound(direction, anchor: $0) }
            
        case .none:
            guard object.holds("part") else {
                reader.report(.form, at: field.pointer)
                return nil
            }
            
            form = PartList(object.field("part"), reader: reader).map { .part($0) }
            if isOrigin, form != nil {
                reader.report(.form, at: field.pointer)
            }
        }
        object.close(in: reader)
        guard reader.problemCount == start, let form else {
            if case let .at(date, _) = form {
                reader.add(.date(date, at: field.pointer.appending("at"), isPartialAllowed: !isOrigin))
            }
            return nil
        }
        
        self = form
        reader.add(.form(form, at: field.pointer, isOrigin: isOrigin))
    }
    
    private init?(
        offsetFrom anchor: Anchor?,
        _ direction: TimeDirection,
        in object: inout FieldObject,
        reader: FormReader
    ) {
        let offset = SpanRange(object.field("offset"), reader: reader)
        let isOrdinal = reader.flag(object.field("ordinal"), holding: true)
        let part = PartList(object.field("part"), reader: reader)
        guard let anchor, let offset else { return nil }
        
        self = .offset(direction, anchor: anchor, offset: offset, isOrdinal: isOrdinal, part: part)
    }
    
    // MARK: - Public
    // MARK: - Private
}
