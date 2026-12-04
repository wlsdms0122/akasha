//
//  ShapeReason.swift
//  Akasha
//

struct ShapeReason: StageReason {
    // MARK: - Property
    // The fields of a reason at the shape stage (AKASHA-1, Refusals), `op` named in full; `nil` is JSON `null`.
    let operation: Int?
    let id: String?
    let file: String?
    let field: String?
    let problem: ShapeProblem
    
    var members: [JSONMember] {
        [
            JSONMember(name: "op", value: JSONValue(operation)),
            JSONMember(name: "id", value: JSONValue(id)),
            JSONMember(name: "file", value: JSONValue(file)),
            JSONMember(name: "field", value: JSONValue(field)),
            JSONMember(name: "problem", value: .string(problem.rawValue))
        ]
    }
    
    // MARK: - Initializer
    init(operation: Int? = nil, id: String? = nil, file: String?, field: String?, problem: ShapeProblem) {
        self.operation = operation
        self.id = id
        self.file = file
        self.field = field
        self.problem = problem
    }
    
    // MARK: - Lifecycle
    static func == (lhs: ShapeReason, rhs: ShapeReason) -> Bool {
        lhs.members == rhs.members
    }
    
    // MARK: - Public
    // MARK: - Private
}
