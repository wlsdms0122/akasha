//
//  QuestionReason.swift
//  Akasha
//

/// One value of a question's input at fault, and what is at fault with it (AKASHA-6, Answers).
struct QuestionReason: Equatable {
    // MARK: - Property
    /// A JSON Pointer to the value within the input.
    let field: String
    let problem: QuestionProblem
    
    var json: JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "field", value: .string(field)),
            JSONMember(name: "problem", value: .string(problem.rawValue))
        ]))
    }
    
    // MARK: - Initializer
    init(field: String, problem: QuestionProblem) {
        self.field = field
        self.problem = problem
    }
    
    // MARK: - Public
    /// Whether it comes before `other`: by `field` and then `problem`, in ascending code point order.
    func precedes(_ other: QuestionReason) -> Bool {
        guard field.utf8.elementsEqual(other.field.utf8) else {
            return field.utf8.lexicographicallyPrecedes(other.field.utf8)
        }
        
        return problem.rawValue.utf8.lexicographicallyPrecedes(other.problem.rawValue.utf8)
    }
    
    // MARK: - Private
}
