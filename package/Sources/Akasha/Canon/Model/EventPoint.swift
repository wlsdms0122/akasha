//
//  EventPoint.swift
//  Akasha
//

/// One of an event's two points (AKASHA-8, Points).
enum EventPoint: String {
    // MARK: - Property
    case start
    case end
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        guard case let .string(text) = field.value, let point = EventPoint(rawValue: text) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        self = point
    }
    
    // MARK: - Public
    // MARK: - Private
}
