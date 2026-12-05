//
//  OpenChange.swift
//  Akasha
//

/// An entry of an impact's `open` (AKASHA-1, Acceptance): an open question, as AKASHA-6 writes it, that appears or
/// goes away, with `"opened"` or `"closed"`.
struct OpenChange: Equatable, Sendable {
    // MARK: - Property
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
