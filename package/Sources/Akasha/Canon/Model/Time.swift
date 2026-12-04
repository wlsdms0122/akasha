//
//  Time.swift
//  Akasha
//

// A time: one form, or an array of one or more forms that all hold (AKASHA-8, Time forms).
struct Time: Equatable {
    // MARK: - Property
    let forms: [TimeForm]
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        guard case let .array(values) = field.value else {
            guard let form = TimeForm(field, reader: reader) else { return nil }
            
            self.forms = [form]
            return
        }
        guard !values.isEmpty, let elements = reader.array(field) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let forms = elements.compactMap { TimeForm($0, reader: reader) }
        guard forms.count == elements.count else { return nil }
        
        self.forms = forms
    }
    
    // MARK: - Public
    // MARK: - Private
}
