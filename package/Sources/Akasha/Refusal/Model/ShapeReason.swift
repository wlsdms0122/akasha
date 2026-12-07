//
//  ShapeReason.swift
//  Akasha
//

struct ShapeReason: PhaseReason {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"op": <integer> | null, "id": <id> | null, "file": <string> | null, "#
        + #""field": <JSON Pointer> | null, "problem": <problem>, "branch"?: <branch id> | null}"#
    static let fields = [
        "op: the index in ops, from 0, of the operation the reason is about, or, for a record the batch put, of its "
            + "last put; otherwise null",
        #"id: the id of the record the reason is about, or, for "absent", the delete's id; otherwise null"#,
        "file: for a world's database, an export's file or a record read from either, where in the world or the "
            + "export it is; otherwise null",
        "field: a JSON Pointer to the value at fault, within the record where id is given, else within the "
            + #"operation, else within file, else within the batch; "" for a batch that is not a JSON object; null "#
            + #"for "locked""#,
        "problem: what is at fault, one of:"
    ] + ShapeProblem.allCases.map { #"  "\#($0.rawValue)": \#($0.meaning)"# } + [
        "branch: written only in a world with branches: for a count of what is counted in each branch, the branch "
            + "it fails in; otherwise null"
    ]
    
    /// The fields of a reason at the shape phase, `op` named in full; `nil` is JSON `null`.
    let operation: Int?
    let id: String?
    let file: String?
    let field: String?
    let problem: ShapeProblem
    let branch: ReasonBranch
    
    var members: [JSONMember] {
        let members = [
            JSONMember(name: "op", value: JSONValue(operation)),
            JSONMember(name: "id", value: JSONValue(id)),
            JSONMember(name: "file", value: JSONValue(file)),
            JSONMember(name: "field", value: JSONValue(field)),
            JSONMember(name: "problem", value: .string(problem.rawValue))
        ]
        guard let value = branch.value else { return members }
        
        return members + [JSONMember(name: "branch", value: value)]
    }
    
    // MARK: - Initializer
    init(
        operation: Int? = nil,
        id: String? = nil,
        file: String?,
        field: String?,
        problem: ShapeProblem,
        branch: ReasonBranch = .unwritten
    ) {
        self.operation = operation
        self.id = id
        self.file = file
        self.field = field
        self.problem = problem
        self.branch = branch
    }
    
    // MARK: - Lifecycle
    static func == (lhs: ShapeReason, rhs: ShapeReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    /// The reason as a world with branches writes it, `branch` `null` where it names none.
    func inBranchedWorld() -> ShapeReason {
        guard case .unwritten = branch else { return self }
        
        return ShapeReason(operation: operation, id: id, file: file, field: field, problem: problem, branch: .none)
    }
    
    // MARK: - Private
}
