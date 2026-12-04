//
//  ShapeReason.swift
//  Akasha
//

struct ShapeReason: Equatable {
    // MARK: - Property
    // The fields of a reason at the shape stage (AKASHA-1, Refusals), `op` named in full; `nil` is JSON `null`.
    let operation: Int?
    let id: String?
    let file: String?
    let field: String?
    let problem: ShapeProblem
    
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
        !lhs.precedes(rhs) && !rhs.precedes(lhs)
    }
    
    // MARK: - Public
    // Reasons are ordered by their fields in the order of the table, `null` before any value, a string by code
    // points and a number by value.
    func precedes(_ other: ShapeReason) -> Bool {
        let orders = [
            order(operation, other.operation),
            order(id, other.id),
            order(file, other.file),
            order(field, other.field),
            order(problem.rawValue, other.problem.rawValue)
        ]
        
        return (orders.first { $0 != 0 } ?? 0) < 0
    }
    
    // MARK: - Private
    private func order(_ left: Int?, _ right: Int?) -> Int {
        switch (left, right) {
        case let (.some(left), .some(right)):
            return left < right ? -1 : left == right ? 0 : 1
            
        default:
            return order(presence: left != nil, right != nil)
        }
    }
    
    private func order(_ left: String?, _ right: String?) -> Int {
        switch (left, right) {
        case let (.some(left), .some(right)):
            return left.utf8.lexicographicallyPrecedes(right.utf8) ? -1 : left.utf8.elementsEqual(right.utf8) ? 0 : 1
            
        default:
            return order(presence: left != nil, right != nil)
        }
    }
    
    private func order(presence left: Bool, _ right: Bool) -> Int {
        left == right ? 0 : left ? 1 : -1
    }
}
