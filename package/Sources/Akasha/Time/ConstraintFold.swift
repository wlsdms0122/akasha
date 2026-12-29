//
//  ConstraintFold.swift
//  Akasha
//

/// The atoms and choices of a network with what the bounds of its atoms outside every disjunction decide folded: an
/// atom they entail holds and one they rule out fails in every placement, so it is taken as true or false, a choice a
/// child of which then holds is dropped, and one left with one child holds by it, its atoms then bounding the rest.
/// Only parts that take one value in every placement are replaced, so the network leaves the same placements.
struct ConstraintFold {
    // MARK: - Property
    /// The atoms outside every disjunction, those of each choice left with one child after them.
    let atoms: [TimeAtom]
    /// The choices left, each child folded.
    let choices: [SearchChoice]
    /// Whether the bounds leave no placement or rule out every child of a choice.
    let isRefuted: Bool
    
    // MARK: - Initializer
    /// The atoms and choices folded over the bounds of the networks `held` gives (`FixedBounds`) with the atoms
    /// settled onto them, until no choice is left with one child; as they are where the bounds leave no placement or
    /// rule out every child of a choice (`isRefuted`).
    init(
        atoms: [TimeAtom],
        choices: [SearchChoice],
        nodeCount: Int,
        held: [(nodes: [Int], network: SettledNetwork?)]
    ) {
        let networks = held.compactMap { part in part.network.map { (nodes: part.nodes, network: $0) } }
        guard !choices.isEmpty, networks.count == held.count else {
            self.atoms = atoms
            self.choices = choices
            self.isRefuted = false
            
            return
        }
        
        let folded = Self.folded(atoms: atoms, choices: choices, nodeCount: nodeCount, held: networks)
        self.atoms = folded?.atoms ?? atoms
        self.choices = folded?.choices ?? choices
        self.isRefuted = folded == nil
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The atoms and choices folded as `init(atoms:choices:nodeCount:held:)` folds them; `nil` where the bounds leave
    /// no placement or rule out every child of a choice.
    private static func folded(
        atoms: [TimeAtom],
        choices: [SearchChoice],
        nodeCount: Int,
        held: [(nodes: [Int], network: SettledNetwork)]
    ) -> (atoms: [TimeAtom], choices: [SearchChoice])? {
        guard var bounds = FixedBounds(nodeCount: nodeCount, held: held, atoms: atoms) else { return nil }
        
        var fixed = atoms
        var open = choices
        while true {
            var forced: [TimeAtom] = []
            var left: [SearchChoice] = []
            for choice in open {
                guard let folded = folded(choice, in: bounds) else { return nil }
                
                switch folded.disjuncts.count {
                case 0:
                    continue
                    
                case 1:
                    let branch = folded.disjuncts[0].conjuncts()
                    forced += branch.atoms
                    left += branch.disjunctions.map { SearchChoice($0, isDefinition: false) }
                    
                default:
                    left.append(folded)
                }
            }
            fixed += forced
            open = left
            guard !forced.isEmpty else { break }
            guard bounds.settle(forced) else { return nil }
        }
        
        return (atoms: fixed, choices: open)
    }
    
    /// The choice with each child folded, and with no child where one holds, as it then holds in every placement;
    /// `nil` where every child fails. A child that fails is dropped as `ComponentNetwork`'s search drops it, a
    /// definition whose first child fails then an ordinary choice.
    private static func folded(_ choice: SearchChoice, in bounds: FixedBounds) -> SearchChoice? {
        var children: [TimeFormula] = []
        var isChanged = false
        var isFirstKept = true
        for (index, child) in choice.disjuncts.enumerated() {
            guard let folded = folded(child, in: bounds) else {
                children.append(child)
                continue
            }
            
            isChanged = true
            if folded.isAlways {
                return SearchChoice([], isDefinition: false)
            }
            if folded.isNever {
                isFirstKept = isFirstKept && index != 0
                continue
            }
            
            children.append(folded)
        }
        guard !children.isEmpty else { return nil }
        guard isChanged else { return choice }
        
        return SearchChoice(children, isDefinition: choice.isDefinition && isFirstKept)
    }
    
    /// The formula with each atom the bounds entail taken as true and each they rule out as false, as
    /// `ComponentNetwork.isMet(_:in:)` and `ComponentNetwork.isAllowed(_:in:)` read them; `nil` where none is.
    private static func folded(_ formula: TimeFormula, in bounds: FixedBounds) -> TimeFormula? {
        switch formula {
        case let .atom(atom):
            if ComponentNetwork.isMet(formula, in: bounds) {
                return .always
            }
            
            return ComponentNetwork.isAllowed(atom, in: bounds) ? nil : .never
            
        case let .conjunction(children):
            let folded = children.map { folded($0, in: bounds) }
            guard folded.contains(where: { $0 != nil }) else {
                return ComponentNetwork.areAllowedInPairs(children, in: bounds) ? nil : .never
            }
            
            let result = TimeFormula.all(zip(folded, children).map { $0 ?? $1 })
            guard case let .conjunction(left) = result else { return result }
            
            return ComponentNetwork.areAllowedInPairs(left, in: bounds) ? result : .never
            
        case let .disjunction(children):
            let folded = children.map { folded($0, in: bounds) }
            guard folded.contains(where: { $0 != nil }) else { return nil }
            
            return .any(zip(folded, children).map { $0 ?? $1 })
        }
    }
}
