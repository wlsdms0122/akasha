//
//  EventSelector.swift
//  Akasha
//

/// The events a `learns` effect's `of` picks, by which one of `during` and `involves` it holds (AKASHA-5, Effects).
enum EventSelector: Equatable {
    // MARK: - Property
    case during(Time)
    case involves(String)
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let held = object.held(among: ["during", "involves"])
        guard held.count == 1 else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let start = reader.problemCount
        let selector: EventSelector?
        if held == ["during"] {
            selector = Time(object.field("during"), reader: reader).map { .during($0) }
        } else {
            selector = reader.id(object.field("involves"), of: .entity).map { .involves($0) }
        }
        object.close(in: reader)
        guard reader.problemCount == start, let selector else { return nil }
        
        self = selector
    }
    
    // MARK: - Public
    // MARK: - Private
}
