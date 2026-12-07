//
//  OpenChange.swift
//  Akasha
//

/// An entry of an impact's `open`: an open question that appears or goes away, with `"opened"` or `"closed"`.
struct OpenChange: Equatable, Sendable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"question": <open question>, "change": "opened" | "closed"}"#
    static let fields = [
        "question: the open question, of a form akasha help ask gives under open",
        #"change: "opened" where it appears, "closed" where it goes away"#
    ]
    
    let question: JSONValue
    let change: String
    /// The branch it is read in, in a world with branches.
    let branch: String?
    
    var json: JSONValue {
        let members = [
            JSONMember(name: "question", value: question),
            JSONMember(name: "change", value: .string(change))
        ]
        let branch = branch.map { [JSONMember(name: "branch", value: .string($0))] } ?? []
        
        return .object(JSONObject(distinct: members + branch))
    }
    
    // MARK: - Initializer
    init(question: JSONValue, change: String, branch: String?) {
        self.question = question
        self.change = change
        self.branch = branch
    }
    
    // MARK: - Public
    // MARK: - Private
}
