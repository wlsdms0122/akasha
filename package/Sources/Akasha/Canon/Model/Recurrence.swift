//
//  Recurrence.swift
//  Akasha
//

/// A record of type `recurrence`: something that happens again and again.
struct Recurrence: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""summary": <string>, what recurs"#,
        #""first": <time>, where the first occurrence starts"#,
        #""every": <span>, how far apart the occurrences start"#,
        #""until"?: <anchor>, no occurrence starts after it"#,
        #""branches"?: [<branch id>], as for an event"#,
        #"An occurrence is recorded as an event with "occurrence_of" only where something is said about it."#
    ]
    /// Its fields Akasha computes nothing from, which are for people.
    static let unreadFields: Set<String> = ["summary"]
    
    let summary: String
    /// Where the first occurrence starts.
    let first: Time
    let every: SpanRange
    /// No occurrence starts after it.
    let until: Anchor?
    /// The branches it holds in, every branch where `nil`.
    let branches: [String]?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let summary = reader.string(object.required("summary", in: reader))
        let first = Time(object.required("first", in: reader), reader: reader, isOrigin: true)
        let every = SpanRange(object.required("every", in: reader), reader: reader)
        let until = Anchor(object.field("until"), bareIdPoint: .start, reader: reader)
        let branches = reader.branches(object.field("branches"))
        guard reader.problemCount == start, let summary, let first, let every else { return nil }
        
        self.summary = summary
        self.first = first
        self.every = every
        self.until = until
        self.branches = branches
    }
    
    // MARK: - Public
    /// Whether it holds in `branch`.
    func holds(in branch: String) -> Bool {
        branches?.contains(branch) ?? true
    }
    
    // MARK: - Private
}
