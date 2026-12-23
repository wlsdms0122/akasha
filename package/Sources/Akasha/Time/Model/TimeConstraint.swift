//
//  TimeConstraint.swift
//  Akasha
//

/// A time constraint: a formula of atoms kept as written. Choosing among the ways a disjunction can hold is the
/// search's work (`TimeNetwork`), so building one never multiplies them out.
struct TimeConstraint: Hashable, Sendable {
    // MARK: - Property
    let formula: TimeFormula
    /// The nodes it defines, where it is a definition: a disjunction whose first child reads them alone, nodes that
    /// stand for no choice of a history, so that a history meets it by that child wherever one can. A truth node's
    /// (`TruthDefinitions`) is its being false, and a rank order's (`PositionBook.rank(of:at:in:)`) the order.
    let defined: [Int]
    
    /// Holds in every placement.
    static var always: TimeConstraint {
        TimeConstraint(formula: .always)
    }
    
    /// Holds in no placement.
    static var never: TimeConstraint {
        TimeConstraint(formula: .never)
    }
    
    /// A condition the atoms cannot state: met by every placement the search tries, known of none.
    static var unknown: TimeConstraint {
        TimeConstraint([.unknown])
    }
    
    var isAlways: Bool {
        formula.isAlways
    }
    
    var isNever: Bool {
        formula.isNever
    }
    
    /// Whether the search makes a choice to meet it.
    var hasChoice: Bool {
        formula.hasChoice
    }
    
    /// The nodes its atoms read.
    var nodes: [Int] {
        formula.atoms.flatMap(\.nodes)
    }
    
    // MARK: - Initializer
    /// Where every atom holds.
    init(_ atoms: [TimeAtom]) {
        self.init(formula: .all(atoms.map { .atom($0) }))
    }
    
    /// Where every atom of some alternative holds.
    init(alternatives: [[TimeAtom]]) {
        self.init(formula: .any(alternatives.map { atoms in .all(atoms.map { .atom($0) }) }))
    }
    
    init(formula: TimeFormula, defined: [Int] = []) {
        self.formula = formula
        self.defined = defined
    }
    
    // MARK: - Public
    /// The constraint that holds where this one does not (`TimeFormula.negation()`).
    func negation() -> TimeConstraint {
        TimeConstraint(formula: formula.negation())
    }
    
    /// Where both hold.
    func and(_ other: TimeConstraint) -> TimeConstraint {
        TimeConstraint(formula: .all([formula, other.formula]))
    }
    
    /// Where either holds.
    func or(_ other: TimeConstraint) -> TimeConstraint {
        TimeConstraint(formula: .any([formula, other.formula]))
    }
    
    /// The same constraint with each atom replaced by the conjunction of those `replacement` gives, no longer a
    /// definition; `nil` where it gives `nil` for one.
    func replacing(_ replacement: (TimeAtom) -> [TimeAtom]?) -> TimeConstraint? {
        formula.replacing(replacement).map { TimeConstraint(formula: $0) }
    }
    
    /// The same constraint with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> TimeConstraint {
        TimeConstraint(formula: formula.renumbered(numbers), defined: defined.map { numbers[$0] ?? $0 })
    }
    
    // MARK: - Private
}
