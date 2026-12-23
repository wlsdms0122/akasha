//
//  Branch.swift
//  Akasha
//

/// A record of type `branch`: a course the world's history takes.
struct Branch: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""summary"?: <string>, the course the world's history takes in it"#,
        #"An event, statement, route or recurrence with "branches" holds in those alone, and every other record in "#
            + "every branch."
    ]
    /// Its fields Akasha computes nothing from, which are for people.
    static let unreadFields: Set<String> = ["summary"]
    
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
