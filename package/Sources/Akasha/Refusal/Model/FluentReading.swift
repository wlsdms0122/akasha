//
//  FluentReading.swift
//  Akasha
//

/// What the records but a statement of a minimal conflicting set give a fluent its proposition reads (AKASHA-1,
/// Refusals): the changes that can be the fluent's last at or before the instant it is read at, and whether no change
/// can be.
struct FluentReading: Equatable, Sendable {
    // MARK: - Property
    /// The fluent without its `value`.
    let fluent: JSONValue
    /// The `stage` and the `at` of the proposition, as the statement writes them.
    let stage: JSONValue?
    let at: JSONValue
    /// In a world with branches, the branch it is read in; `nil` elsewhere, where it is not written.
    let branch: String?
    /// In the order of AKASHA-1, Refusals.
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
