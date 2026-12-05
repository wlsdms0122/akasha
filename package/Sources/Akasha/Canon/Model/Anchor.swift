//
//  Anchor.swift
//  Akasha
//

/// An event's point a record names (AKASHA-8, Points). A `mark` names one in a `truth` question only, so a record
/// holding it is not of the form.
struct Anchor: Equatable {
    // MARK: - Property
    let event: String
    let point: EventPoint
    
    // MARK: - Initializer
    init(event: String, point: EventPoint) {
        self.event = event
        self.point = point
    }
    
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        if case .string = field.value {
            guard let event = reader.id(field, of: .event) else { return nil }
            
            self.init(event: event, point: .start)
            return
        }
        guard var object = reader.object(field) else { return nil }
        guard object.held(among: ["event", "mark"]) == ["event"] else {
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
