//
//  CheckReason.swift
//  Akasha
//

struct CheckReason: StageReason {
    // MARK: - Property
    // The name of the failing check, and the fields the spec that defines it gives, in the order it gives them.
    let check: String
    let fields: [JSONMember]
    
    var members: [JSONMember] {
        [JSONMember(name: "check", value: .string(check))] + fields
    }
    
    // MARK: - Initializer
    init(check: String, fields: [JSONMember]) {
        self.check = check
        self.fields = fields
    }
    
    // MARK: - Lifecycle
    static func == (lhs: CheckReason, rhs: CheckReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    // MARK: - Private
}
