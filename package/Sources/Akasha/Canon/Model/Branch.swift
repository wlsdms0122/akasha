//
//  Branch.swift
//  Akasha
//

/// A record of type `branch`: a course the world's history takes (AKASHA-9, The branch record).
struct Branch: Equatable {
    // MARK: - Property
    let summary: String?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let summary = reader.string(object.field("summary"))
        guard reader.problemCount == start else { return nil }
        
        self.summary = summary
    }
    
    // MARK: - Public
    // MARK: - Private
}
