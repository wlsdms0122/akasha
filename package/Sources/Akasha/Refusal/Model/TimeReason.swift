//
//  TimeReason.swift
//  Akasha
//

struct TimeReason: PhaseReason {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"id": <id>, "branches"?: [<branch id>], "constraints": {<JSON Pointer>: <value>}, "#
        + #""points": [{"point": <point>, "allows": <range>}], "fluents"?: [<fluent reading>]}"#
    static let fields = [
        "id: a record of the minimal conflicting set, records the time constraints of which no history meets "
            + "together, one reason each",
        "branches: written only in a world with branches: the branches the record holds in",
        "constraints: each value of the record that makes a time constraint, by a JSON Pointer to it within the "
            + "record, as the record writes it",
        "points: each point those constraints place, with allows, the range the rest of the set allows it, null on a "
            + "side the rest does not bound; a <point> is one of:"
    ] + TimePoint.forms.map { "  \($0)" } + [
        "fluents: written only for a statement whose proposition reads a fluent, or a named entity's knowing or "
            + "believing, itself or inside not and in, and inside what a knows knows: for each, what the records but "
            + "the statement give it where it is read, none where they allow no history, a <fluent reading> "
            + "\(FluentReading.form)"
    ] + FluentReading.fields.map { "  \($0)" }
    
    /// A record of the minimal conflicting set.
    let id: String
    /// In a world with branches, the branches the record holds in, in ascending code point order; `nil` elsewhere,
    /// where it is not written.
    let branches: [String]?
    /// From a JSON Pointer within the record to the value there, as the record writes it, for each value of the
    /// record that makes a time constraint.
    let constraints: JSONObject
    /// One for each point those constraints place, in the order refusals are written in.
    let points: [PointRange]
    /// For a statement whose proposition reads an `attribute` or `relation` fluent, what the records but the statement
    /// give each fluent it reads, in the order refusals are written in; `nil` elsewhere, where it is not written.
    let fluents: [FluentReading]?
    
    var members: [JSONMember] {
        var members = [JSONMember(name: "id", value: .string(id))]
        if let branches {
            members.append(JSONMember(name: "branches", value: .array(branches.map { .string($0) })))
        }
        
        members += [
            JSONMember(name: "constraints", value: .object(constraints)),
            JSONMember(name: "points", value: .array(points.map(\.json)))
        ]
        if let fluents {
            members.append(JSONMember(name: "fluents", value: .array(fluents.map(\.json))))
        }
        
        return members
    }
    
    // MARK: - Initializer
    init(
        id: String,
        branches: [String]? = nil,
        constraints: JSONObject,
        points: [PointRange],
        fluents: [FluentReading]? = nil
    ) {
        let order = ReasonOrder()
        
        self.id = id
        self.branches = branches
        self.constraints = constraints
        self.points = points.sorted { order.precedes($0.point.key, $1.point.key) }
        self.fluents = fluents
    }
    
    // MARK: - Lifecycle
    static func == (lhs: TimeReason, rhs: TimeReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    // MARK: - Private
}
