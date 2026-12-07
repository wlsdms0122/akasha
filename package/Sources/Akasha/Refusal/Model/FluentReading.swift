//
//  FluentReading.swift
//  Akasha
//

/// What the records but a statement of a minimal conflicting set give a fluent its proposition reads: the changes that
/// can be the fluent's last at or before the instant it is read at, and whether no change can be.
struct FluentReading: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"fluent": <fluent without value>, "stage"?: <event id>, "at": <anchor or time>, "#
        + #""branch"?: <branch id>, "by": [<change>], "initial": <boolean>}"#
    static let fields = [
        "fluent, stage, at: the proposition's fluent without its value, its stage and its at, as the statement "
            + "writes them",
        "branch: written only in a world with branches: the branch it is read in",
        "by: each change of the fluent that in some history is its last at or before the instant read, as "
            + #"{"id": <id>, "field": <JSON Pointer>, "value": <value>}: the record that makes it, where in that "#
            + "record, and the value there as the record writes it",
        "initial: true where in some history the fluent has no change by then, so its value before its first "
            + "change holds"
    ]
    
    /// The fluent without its `value`.
    let fluent: JSONValue
    /// The `stage` and the `at` of the proposition, as the statement writes them.
    let stage: JSONValue?
    let at: JSONValue
    /// In a world with branches, the branch it is read in; `nil` elsewhere, where it is not written.
    let branch: String?
    /// In the order refusals are written in.
    let changes: [RecordValue]
    let isInitial: Bool
    
    var json: JSONValue {
        var members = [JSONMember(name: "fluent", value: fluent)]
        if let stage {
            members.append(JSONMember(name: "stage", value: stage))
        }
        members.append(JSONMember(name: "at", value: at))
        if let branch {
            members.append(JSONMember(name: "branch", value: .string(branch)))
        }
        
        return .object(JSONObject(distinct: members + [
            JSONMember(name: "by", value: .array(changes.map(\.json))),
            JSONMember(name: "initial", value: .bool(isInitial))
        ]))
    }
    
    // MARK: - Initializer
    init(
        fluent: JSONValue,
        stage: JSONValue? = nil,
        at: JSONValue,
        branch: String? = nil,
        changes: [RecordValue],
        isInitial: Bool
    ) {
        let order = ReasonOrder()
        
        self.fluent = fluent
        self.stage = stage
        self.at = at
        self.branch = branch
        self.changes = changes.sorted { order.precedes($0.key, $1.key) }
        self.isInitial = isInitial
    }
    
    // MARK: - Public
    // MARK: - Private
}
