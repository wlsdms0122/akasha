//
//  Time.swift
//  Akasha
//

/// A time: one form, or an array of one or more forms that all hold.
struct Time: Equatable {
    // MARK: - Property
    let forms: [TimeForm]
    
    // MARK: - Initializer
    /// Where `isOrigin`, it places an origin, the point a calendar's or an era's dates or a recurrence's occurrences
    /// are counted from, so none of its forms is a part form or has a partial date.
    init?(_ field: Field?, reader: FormReader, isOrigin: Bool = false) {
        guard let field else { return nil }
        guard case let .array(values) = field.value else {
            guard let form = TimeForm(field, reader: reader, isOrigin: isOrigin) else {
                return nil
            }
            
            self.forms = [form]
            return
        }
        guard !values.isEmpty, let elements = reader.array(field) else {
            reader.report(.form, at: field.pointer)
            return nil
        }
        
        let forms = elements.compactMap { TimeForm($0, reader: reader, isOrigin: isOrigin) }
        guard forms.count == elements.count else { return nil }
        
        self.forms = forms
    }
    
    // MARK: - Public
    // MARK: - Private
}
