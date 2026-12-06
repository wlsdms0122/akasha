//
//  ShapeReason.swift
//  Akasha
//

struct ShapeReason: PhaseReason {
    // MARK: - Property
    /// The fields of a reason at the shape phase (AKASHA-1, Refusals), `op` named in full; `nil` is JSON `null`.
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
    /// The reason as a world with branches writes it, `branch` `null` where it names none (AKASHA-1, Refusals).
    func inBranchedWorld() -> ShapeReason {
        guard case .unwritten = branch else { return self }
        
        return ShapeReason(operation: operation, id: id, file: file, field: field, problem: problem, branch: .none)
    }
    
    // MARK: - Private
}
