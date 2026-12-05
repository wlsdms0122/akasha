//
//  TruthDefinitions.swift
//  Akasha
//

/// Truth nodes that stand for constraints within one reading (a definitional encoding, Plaisted-Greenbaum's
/// polarity-aware form of Tseitin's): where a node is true, the constraint it stands for holds, as one constraint the
/// reading carries beside its own (`constraints`). A reading uses a node only where it would use the constraint, and
/// never negates it, so a placement meets the reading with the node where it meets it with the constraint: the node
/// may be true wherever the constraint holds, and is false elsewhere. A conjunction of nodes is one alternative of
/// atoms where the conjunction of what they stand for would be the product of their alternatives. The nodes are not
/// choices of a history.
///
/// A class, as every copy of one `ContainmentReader` defines into one set.
final class TruthDefinitions {
    // MARK: - Property
    private let table: PointTable
    /// By name, the nodes made with one.
    private var nodes: [[String]: Int] = [:]
    private var definitions: [TimeConstraint] = []
    
    /// The constraints that define the nodes, in the order made.
    var constraints: [TimeConstraint] {
        definitions
    }
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The constraint, where it has one alternative or none; otherwise a node of its own that stands for it.
    func truth(of constraint: TimeConstraint) -> TimeConstraint {
        guard constraint.alternatives.count > 1 else { return constraint }
        
        let node = table.makeNode()
        define(node, as: constraint)
        
        return ChoiceTable.truth(of: node, isNegated: false)
    }
    
    /// The node named `name`, made the first time it is read and standing for what `constraint` gives, which is read
    /// after the node is named: a reading of it that comes back to the node reads the node.
    func truth(named name: [String], of constraint: () -> TimeConstraint) -> TimeConstraint {
        if let node = nodes[name] {
            return ChoiceTable.truth(of: node, isNegated: false)
        }
        
        let node = table.makeNode()
        nodes[name] = node
        define(node, as: constraint())
        
        return ChoiceTable.truth(of: node, isNegated: false)
    }
    
    // MARK: - Private
    private func define(_ node: Int, as constraint: TimeConstraint) {
        definitions.append(ChoiceTable.truth(of: node, isNegated: true).or(constraint))
    }
}
