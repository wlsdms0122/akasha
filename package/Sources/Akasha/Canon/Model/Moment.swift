//
//  Moment.swift
//  Akasha
//

/// An anchor or a time, where a proposition is read or a presence begins or ends: a string or an object holding
/// `event` or `mark` is an anchor, an array or any other object a time (AKASHA-8; AKASHA-1, Validation).
enum Moment: Equatable {
    // MARK: - Property
    case anchor(Anchor)
    case time(Time)
    /// The instants from one point to the other, both included, which a question reads and no record writes.
    case span(TimePoint, TimePoint)
    
    /// Whether it is a time or a span, whose negation holds at every instant of it.
    var isWindow: Bool {
        guard case .anchor = self else { return true }
        
        return false
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        
        switch field.value {
        case .string:
            guard let anchor = Anchor(field, bareIdPoint: .start, reader: reader) else { return nil }
            
            self = .anchor(anchor)
            
        case let .object(object) where object["event"] != nil || object["mark"] != nil:
            guard let anchor = Anchor(field, bareIdPoint: .start, reader: reader) else { return nil }
            
            self = .anchor(anchor)
            
        default:
            guard let time = Time(field, reader: reader) else { return nil }
            
            self = .time(time)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
