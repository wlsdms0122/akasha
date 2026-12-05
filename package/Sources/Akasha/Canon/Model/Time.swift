//
//  Time.swift
//  Akasha
//

/// A time: one form, or an array of one or more forms that all hold (AKASHA-8, Time forms).
struct Time: Equatable {
    // MARK: - Property
    let forms: [TimeForm]
    
    // MARK: - Initializer
    /// A partial date stands in its forms' `at` where `isPartialDateAllowed` (AKASHA-3, Instants and granules).
    init?(_ field: Field?, reader: FormReader, isPartialDateAllowed: Bool = true) {
        guard let field else { return nil }
        guard case let .array(values) = field.value else {
            guard let form = TimeForm(field, reader: reader, isPartialDateAllowed: isPartialDateAllowed) else {
                return nil
            }
            
            self.forms = [form]
            return
        }
        guard !values.isEmpty, let elements = reader.array(field) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let forms = elements.compactMap { TimeForm($0, reader: reader, isPartialDateAllowed: isPartialDateAllowed) }
        guard forms.count == elements.count else { return nil }
        
        self.forms = forms
    }
    
    // MARK: - Public
    // MARK: - Private
}
