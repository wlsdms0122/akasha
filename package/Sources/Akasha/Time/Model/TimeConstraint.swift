//
//  TimeConstraint.swift
//  Akasha
//

/// A time constraint: one of `alternatives` holds, each a set of atoms that all hold. Most have one; a negated form
/// has one for each way a point can lie outside it.
struct TimeConstraint {
    // MARK: - Property
    let alternatives: [[TimeAtom]]
    /// The truth node it defines, where it is a definition (`TruthDefinitions`): its first alternative is the node's
    /// being false, and every other constraint reads the node true or not at all.
    let defined: Int?
    
    /// Holds in every placement.
    static var always: TimeConstraint {
        TimeConstraint([])
    }
    
    /// Holds in no placement.
    static var never: TimeConstraint {
        TimeConstraint(alternatives: [])
    }
    
    /// A condition the atoms cannot state: met by every placement the search tries, known of none.
    static var unknown: TimeConstraint {
        TimeConstraint([.unknown])
    }
    
    /// The nodes its atoms read.
    var nodes: [Int] {
        alternatives.flatMap { $0.flatMap(\.nodes) }
    }
    
    // MARK: - Initializer
    init(_ atoms: [TimeAtom]) {
        self.alternatives = [atoms]
        self.defined = nil
    }
    
    init(alternatives: [[TimeAtom]], defined: Int? = nil) {
        self.alternatives = alternatives
        self.defined = defined
    }
    
    // MARK: - Public
    /// The constraint that holds where this one does not: for each alternative one of its atoms fails, so one
    /// alternative for each way of picking a failing atom from each. An alternative that never holds fails already.
    /// An atom the atoms cannot negate fails as `.unknown`; past `alternatives` ways the result is `unknown`, which is
    /// looser than the exact negation.
    func negation() -> TimeConstraint {
        var result: [[TimeAtom]] = [[]]
        for alternative in alternatives {
            guard !alternative.contains(where: \.isNever) else { continue }
            
            let failures = alternative.flatMap { $0.negation() }
            result = result.flatMap { prefix in failures.map { prefix + [$0] } }
            guard ResourceLimits.current.allows(result.count, within: .alternatives) else { return .unknown }
        }
        
        return TimeConstraint(alternatives: result)
    }
    
    /// Where both hold: one alternative for each pair; `unknown` where they number more than `alternatives`.
    func and(_ other: TimeConstraint) -> TimeConstraint {
        let count = alternatives.count.multipliedReportingOverflow(by: other.alternatives.count)
        let limits = ResourceLimits.current
        guard !count.overflow, limits.allows(count.partialValue, within: .alternatives) else { return .unknown }
        
        return TimeConstraint(alternatives: alternatives.flatMap { first in
            other.alternatives.map { first + $0 }
        })
    }
    
    /// Where either holds; `unknown` where the alternatives number more than `alternatives`.
    func or(_ other: TimeConstraint) -> TimeConstraint {
        let count = alternatives.count + other.alternatives.count
        guard ResourceLimits.current.allows(count, within: .alternatives) else { return .unknown }
        
        return TimeConstraint(alternatives: alternatives + other.alternatives)
    }
    
    /// The same constraint with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> TimeConstraint {
        TimeConstraint(
            alternatives: alternatives.map { $0.map { $0.renumbered(numbers) } },
            defined: defined.map { numbers[$0] ?? $0 }
        )
    }
    
    // MARK: - Private
}
