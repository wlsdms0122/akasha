//
//  SearchChoice.swift
//  Akasha
//

/// A constraint of more than one alternative, as `TimeNetwork`'s search holds it while it drops alternatives.
struct SearchChoice {
    // MARK: - Property
    let alternatives: [[TimeAtom]]
    /// Whether it defines a truth node (`TimeConstraint.defined`) and its first alternative, the node's being false,
    /// is left.
    let isDefinition: Bool
    
    // MARK: - Initializer
    init(_ constraint: TimeConstraint) {
        self.init(alternatives: constraint.alternatives, isDefinition: constraint.defined != nil)
    }
    
    private init(alternatives: [[TimeAtom]], isDefinition: Bool) {
        self.alternatives = alternatives
        self.isDefinition = isDefinition
    }
    
    // MARK: - Public
    /// The choice of the alternatives `isIncluded` keeps; a definition whose first alternative it drops is an
    /// ordinary choice.
    func filter(_ isIncluded: ([TimeAtom]) -> Bool) -> SearchChoice {
        SearchChoice(
            alternatives: alternatives.filter(isIncluded),
            isDefinition: isDefinition && isIncluded(alternatives[0])
        )
    }
    
    /// The same alternatives as an ordinary choice.
    func branched() -> SearchChoice {
        SearchChoice(alternatives: alternatives, isDefinition: false)
    }
    
    // MARK: - Private
}
