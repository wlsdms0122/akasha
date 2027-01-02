//
//  Route.swift
//  Akasha
//

/// A record of type `route`: the least time anyone, or anyone by `means`, takes between two places.
struct Route: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""a": <place id>, "b": <place id>, the two places it joins, either way"#,
        #""travel": <span>, the least time anyone, or anyone by its means, takes between them"#,
        #""means"?: <string>, the means of travel it is for, such as "horse": it then bounds only the trips whose "#
            + "location effect names that means, and no trip that names none; without it, it bounds every trip, "
            + "whatever its means",
        #""period"?: <time>, it can be taken only at the instants the time allows"#,
        #""branches"?: [<branch id>], as for an event"#,
        #"Routes joined one after another bound no trip: one quicker than they take together opens a question of kind "#
            + #""route" and is not refused for it. To hold a trip to a time, record a route between its two places."#
    ]
    
    /// The route's `a` and `b`, which it joins either way.
    let places: [String]
    let travel: SpanRange
    let means: CodePointString?
    let period: Time?
    /// The branches it holds in, every branch where `nil`.
    let branches: [String]?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let first = reader.id(object.required("a", in: reader), of: .place)
        let second = reader.id(object.required("b", in: reader), of: .place)
        let travel = SpanRange(object.required("travel", in: reader), reader: reader)
        let means = reader.codePoints(object.field("means"))
        let period = Time(object.field("period"), reader: reader)
        let branches = reader.branches(object.field("branches"))
        guard reader.problemCount == start, let first, let second, let travel else { return nil }
        
        self.places = [first, second]
        self.travel = travel
        self.means = means
        self.period = period
        self.branches = branches
    }
    
    // MARK: - Public
    /// Whether it holds in `branch`; `nil` is the one branch of a world without branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        return branches?.contains(branch) ?? true
    }
    
    // MARK: - Private
}
