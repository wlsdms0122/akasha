//
//  TruthChange.swift
//  Akasha
//

/// An entry of an impact's `truth`: a claim or statement whose truth differs before and after a batch, that is new, or
/// that is gone (AKASHA-1, Acceptance). Each truth is `"true"`, `"false"` or `"open"`, and `nil` on the side that does
/// not hold it.
struct TruthChange: Equatable, Sendable {
    // MARK: - Property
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
