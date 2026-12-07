//
//  CheckReason.swift
//  Akasha
//

struct CheckReason: PhaseReason {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"check": <name>, "branch"?: <branch id>, ...}"#
    static let fields = [
        "check: the name of the check that fails in every history, beside which the reason holds that check's fields",
        "branch: written only in a world with branches: the branch the check fails in"
    ]
    
    /// The name of the failing check, and the fields the spec that defines it gives, in the order it gives them.
    let check: String
    /// In a world with branches, the branch the check fails in; `nil` elsewhere, where it is not written.
    let branch: String?
    let fields: [JSONMember]
    
    /// The branch before the check's fields, which orders reasons by it first.
    var members: [JSONMember] {
        let branch = branch.map { [JSONMember(name: "branch", value: .string($0))] } ?? []
        
        return [JSONMember(name: "check", value: .string(check))] + branch + fields
    }
    
    // MARK: - Initializer
    init(check: String, branch: String? = nil, fields: [JSONMember]) {
        self.check = check
        self.branch = branch
        self.fields = fields
    }
    
    // MARK: - Lifecycle
    static func == (lhs: CheckReason, rhs: CheckReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    // MARK: - Private
}
