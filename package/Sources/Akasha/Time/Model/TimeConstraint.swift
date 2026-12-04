//
//  TimeConstraint.swift
//  Akasha
//

// A time constraint: one of `alternatives` holds, each a set of atoms that all hold. Most have one; a negated form
// has one for each way a point can lie outside it.
struct TimeConstraint {
    // MARK: - Property
    let alternatives: [[TimeAtom]]
    
    // MARK: - Initializer
    init(_ atoms: [TimeAtom]) {
        self.alternatives = [atoms]
    }
    
    init(alternatives: [[TimeAtom]]) {
        self.alternatives = alternatives
    }
    
    // MARK: - Public
    // MARK: - Private
}
