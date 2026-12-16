//
//  DefinitionalForm.swift
//  Akasha
//

/// A constraint in definitional form: the constraint, which may read nodes made for it, and the constraints held beside
/// it, the definitions of those nodes among them (`TruthDefinitions`), each holding whether or not the constraint does.
/// Combined under a connective, the constraints combine and the definitions stay at the top, where the search reads
/// each that defines nodes as a definition (`TimeConstraint.defined`); a connective drops that.
struct DefinitionalForm {
    // MARK: - Property
    let constraint: TimeConstraint
    let definitions: [TimeConstraint]
    
    /// The constraints that hold together at the top: the constraint, then the definitions.
    var constraints: [TimeConstraint] {
        [constraint] + definitions
    }
    
    // MARK: - Initializer
    init(_ constraint: TimeConstraint, definitions: [TimeConstraint] = []) {
        self.constraint = constraint
        self.definitions = definitions
    }
    
    /// Where every one of `constraints` holds, each of which holds at the top: those that define nodes, which hold
    /// whatever the others give, are held beside the conjunction of the others.
    init(conjunction constraints: [TimeConstraint]) {
        let defining = constraints.filter { !$0.defined.isEmpty }
        let others = constraints.filter(\.defined.isEmpty)
        
        self.init(others.reduce(TimeConstraint.always) { $0.and($1) }, definitions: defining)
    }
    
    // MARK: - Public
    /// Where both hold, with the definitions of both.
    func and(_ other: DefinitionalForm) -> DefinitionalForm {
        DefinitionalForm(constraint.and(other.constraint), definitions: definitions + other.definitions)
    }
    
    /// Where either holds, with the definitions of both.
    func or(_ other: DefinitionalForm) -> DefinitionalForm {
        DefinitionalForm(constraint.or(other.constraint), definitions: definitions + other.definitions)
    }
    
    // MARK: - Private
}
