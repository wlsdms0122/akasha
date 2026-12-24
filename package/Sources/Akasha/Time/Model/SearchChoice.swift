//
//  SearchChoice.swift
//  Akasha
//

/// A disjunction of a time constraint, as `TimeNetwork`'s search holds it while it drops the children the bounds rule
/// out: a choice point, one branch for each child left.
struct SearchChoice: Equatable {
    // MARK: - Property
    let disjuncts: [TimeFormula]
    /// Whether it is a definition (`TimeConstraint.defined`) and its first child, which reads the nodes it defines
    /// alone, is left.
    let isDefinition: Bool
    
    /// The nodes its children's atoms read.
    var nodes: [Int] {
        disjuncts.flatMap { $0.atoms.flatMap(\.nodes) }
    }
    
    /// The choice of the ways its children are known to hold (`TimeFormula.certain`).
    var certain: SearchChoice {
        let known = filter { !$0.isLoose }
        
        return SearchChoice(known.disjuncts.map(\.certain), isDefinition: known.isDefinition)
    }
    
    // MARK: - Initializer
    init(_ disjuncts: [TimeFormula], isDefinition: Bool) {
        self.disjuncts = disjuncts
        self.isDefinition = isDefinition
    }
    
    // MARK: - Public
    /// The choice of the children `isIncluded` keeps; a definition whose first child it drops is an ordinary choice.
    func filter(_ isIncluded: (TimeFormula) -> Bool) -> SearchChoice {
        SearchChoice(disjuncts.filter(isIncluded), isDefinition: isDefinition && isIncluded(disjuncts[0]))
    }
    
    /// The choice of the children `isKept` marks at their places; a definition whose first child it drops is an
    /// ordinary choice.
    func keeping(_ isKept: [Bool]) -> SearchChoice {
        let kept = zip(disjuncts, isKept).filter(\.1).map(\.0)
        
        return SearchChoice(kept, isDefinition: isDefinition && isKept[0])
    }
    
    /// The same children as an ordinary choice.
    func branched() -> SearchChoice {
        SearchChoice(disjuncts, isDefinition: false)
    }
    
    /// The same choice with each node `numbers` holds read as its number there.
    func renumbered(_ numbers: [Int: Int]) -> SearchChoice {
        SearchChoice(disjuncts.map { $0.renumbered(numbers) }, isDefinition: isDefinition)
    }
    
    // MARK: - Private
}
