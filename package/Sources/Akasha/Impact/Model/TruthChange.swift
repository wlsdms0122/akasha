//
//  TruthChange.swift
//  Akasha
//

/// An entry of an impact's `truth`: a claim or statement whose truth differs before and after a batch, that is new, or
/// that is gone. Each truth is `"true"`, `"false"` or `"open"`, and `nil` on the side that does not hold it.
struct TruthChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"claim": <name> or "statement": <id>, "old": <truth> | null, "new": <truth> | null}"#
    static let fields = [
        "claim: the claim's name, <event id>/<n>, n the index of its says or believes effect in the event's effects",
        "statement: the statement",
        "old, new: its truth before, null where it is new, and after, null where it is gone"
    ]
    
    let subject: TruthSubject
    let old: String?
    let new: String?
    /// The branch it is read in, in a world with branches.
    let branch: String?
    
    var json: JSONValue {
        let members = [
            subject.member,
            JSONMember(name: "old", value: JSONValue(old)),
            JSONMember(name: "new", value: JSONValue(new))
        ]
        let branch = branch.map { [JSONMember(name: "branch", value: .string($0))] } ?? []
        
        return .object(JSONObject(distinct: members + branch))
    }
    
    // MARK: - Initializer
    init(subject: TruthSubject, old: String?, new: String?, branch: String?) {
        self.subject = subject
        self.old = old
        self.new = new
        self.branch = branch
    }
    
    // MARK: - Public
    // MARK: - Private
}
