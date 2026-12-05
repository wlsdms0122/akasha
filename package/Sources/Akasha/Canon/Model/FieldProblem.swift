//
//  FieldProblem.swift
//  Akasha
//

/// A value of a record not of its form, before the copy locates it.
struct FieldProblem: Equatable {
    // MARK: - Property
    let pointer: JSONPointer
    let problem: ShapeProblem
    
    // MARK: - Initializer
    init(pointer: JSONPointer, problem: ShapeProblem) {
        self.pointer = pointer
        self.problem = problem
    }
    
    // MARK: - Public
    func reason(about id: String, in copy: WorldCopy) -> ShapeReason {
        copy.reason(about: id, field: pointer.text, problem: problem)
    }
    
    // MARK: - Private
}
