//
//  ReferenceReason.swift
//  Akasha
//

struct ReferenceReason: PhaseReason {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"id": <id>, "field": <JSON Pointer>, "target": <id>, "problem": <problem>}"#
    static let fields = [
        "id: the referring record",
        "field: a JSON Pointer to the reference within it",
        "target: the id referred to",
        "problem: what is at fault, one of:"
    ] + ReferenceProblem.allCases.map { #"  "\#($0.rawValue)": \#($0.meaning)"# }
    
    /// The referring record, a JSON Pointer to the reference within it, and the id referred to.
    let id: String
    let field: String
    let target: String
    let problem: ReferenceProblem
    
    var members: [JSONMember] {
        [
            JSONMember(name: "id", value: .string(id)),
            JSONMember(name: "field", value: .string(field)),
            JSONMember(name: "target", value: .string(target)),
            JSONMember(name: "problem", value: .string(problem.rawValue))
        ]
    }
    
    // MARK: - Initializer
    init(id: String, field: String, target: String, problem: ReferenceProblem) {
        self.id = id
        self.field = field
        self.target = target
        self.problem = problem
    }
    
    // MARK: - Lifecycle
    static func == (lhs: ReferenceReason, rhs: ReferenceReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    // MARK: - Private
}
