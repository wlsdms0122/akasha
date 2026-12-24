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
    func reason(at place: RecordPlace, in copy: WorldCopy) -> ShapeReason {
        copy.reason(at: place, field: pointer, problem: problem)
    }
    
    // MARK: - Private
}
