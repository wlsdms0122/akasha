//
//  TimeForm.swift
//  Akasha
//

/// One form of a time (AKASHA-8, Time forms), named by the first of `at`, `after`, `before` it holds, an `after` or
/// a `before` an offset form with `offset` and a `within` form without, and by `part` where it holds none of them.
enum TimeForm: Equatable {
    // MARK: - Property
    case at(CalendarDate, part: PartList?)
    case offset(TimeDirection, anchor: Anchor, offset: SpanRange, isOrdinal: Bool, part: PartList?)
    case within(TimeDirection, anchor: Anchor, within: Span?)
    case part(PartList)
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader, isPartialDateAllowed: Bool) {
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
                : anchor.map { .within(direction, anchor: $0, within: Span(object.field("within"), reader: reader)) }
            
        case .none:
            guard object.holds("part") else {
                reader.report(.form, at: field.pointer)
                return nil
            }
            
            form = PartList(object.field("part"), reader: reader).map { .part($0) }
        }
        object.close(in: reader)
        guard reader.problemCount == start, let form else { return nil }
        
        self = form
        reader.add(.form(form, at: field.pointer, isPartialDateAllowed: isPartialDateAllowed))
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
