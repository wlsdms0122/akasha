//
//  PartList.swift
//  Akasha
//

// A part list (AKASHA-3): a part's name, an array of them, or `{"calendar": <id>, "part": <either>}`.
struct PartList: Equatable {
    // MARK: - Property
    // Of the form's calendar where `nil` (AKASHA-8, Time forms).
    let calendar: String?
    let parts: [String]
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field else { return nil }
        guard case .object = field.value else {
            guard let parts = PartList.parts(field, reader: reader) else { return nil }
            
            self.calendar = nil
            self.parts = parts
            return
        }
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let calendar = reader.id(object.required("calendar", in: reader), of: .calendar)
        let parts = object.required("part", in: reader).flatMap { PartList.parts($0, reader: reader) }
        object.close(in: reader)
        guard reader.problemCount == start, let calendar, let parts else { return nil }
        
        self.calendar = calendar
        self.parts = parts
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func parts(_ field: Field, reader: FormReader) -> [String]? {
        guard case .array = field.value else { return reader.string(field).map { [$0] } }
        
        return reader.strings(field)
    }
}
