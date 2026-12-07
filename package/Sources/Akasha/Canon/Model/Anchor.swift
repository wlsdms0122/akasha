//
//  Anchor.swift
//  Akasha
//

/// An event's point a record or a question's input names. In an input, `{"mark": <name>}` names the start of the event
/// of a mark of its view; a record's reader holds no marks, so a record naming one is not of the form.
struct Anchor: Equatable {
    // MARK: - Property
    let event: String
    let point: EventPoint
    
    // MARK: - Initializer
    init(event: String, point: EventPoint) {
        self.event = event
        self.point = point
    }
    
    /// `bareIdPoint` is the point a bare event id names, which the form holding the anchor decides.
    init?(_ field: Field?, bareIdPoint: EventPoint, reader: FormReader) {
        guard let field else { return nil }
        if case .string = field.value {
            guard let event = reader.id(field, of: .event) else { return nil }
            
            self.init(event: event, point: bareIdPoint)
            return
        }
        if case let .object(written) = field.value, written["mark"] != nil {
            guard
                written.members.count == 1,
                case let .string(name)? = written["mark"],
                let event = reader.marks[name]
            else {
                reader.report(.form, at: field.pointer)
                return nil
            }
            
            self.init(event: event, point: .start)
            return
        }
        guard var object = reader.object(field) else { return nil }
        guard object.holds("event") else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let event = reader.id(object.required("event", in: reader), of: .event)
        let point = EventPoint(object.required("point", in: reader), reader: reader)
        object.close(in: reader)
        guard reader.problemCount == start, let event, let point else { return nil }
        
        self.init(event: event, point: point)
    }
    
    // MARK: - Public
    // MARK: - Private
}
