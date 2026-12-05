//
//  Learning.swift
//  Akasha
//

/// What a `learns` effect makes known: the events its `of` names, by id or by a selector, or the proposition its
/// `that` gives (AKASHA-5, Effects).
indirect enum Learning: Equatable {
    // MARK: - Property
    case event(String)
    case selected(EventSelector)
    case proposition(Proposition)
    
    // MARK: - Initializer
    /// Exactly one of `of` and `that`, else `"form"` at the effect.
    init?(_ object: inout FieldObject, reader: FormReader) {
        let isOf = object.holds("of")
        let of = object.field("of").flatMap { Learning(of: $0, reader: reader) }
        let proposition = Proposition(object.field("that"), reader: reader)
        guard isOf != object.holds("that") else {
            reader.report(.form, at: object.pointer)
            return nil
        }
        guard let learning = of ?? proposition.map({ .proposition($0) }) else { return nil }
        
        self = learning
    }
    
    private init?(of field: Field, reader: FormReader) {
        guard case .object = field.value else {
            guard let event = reader.id(field, of: .event) else { return nil }
            
            self = .event(event)
            return
        }
        guard let selector = EventSelector(field, reader: reader) else { return nil }
        
        self = .selected(selector)
    }
    
    // MARK: - Public
    // MARK: - Private
}
