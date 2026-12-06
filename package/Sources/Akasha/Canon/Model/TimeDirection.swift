//
//  TimeDirection.swift
//  Akasha
//

/// Which side of its anchor a time form places a point (AKASHA-8, Time forms).
enum TimeDirection: String {
    // MARK: - Property
    case after
    case before
    
    /// The point of an event a bare event id names as this form's anchor: `after` the event is after its end and
    /// `before` it is before its start, so the window lies wholly outside the event (Allen interval algebra; AKASHA-8,
    /// Points).
    var anchorPoint: EventPoint {
        switch self {
        case .after:
            return .end
            
        case .before:
            return .start
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
