//
//  TruthDefinitions.swift
//  Akasha
//

/// Truth nodes that stand for constraints within one reading (Tseitin's definitional encoding, in Plaisted-Greenbaum's
/// one-sided form): a node is defined by one constraint, the node false or the constraint it stands for, and a reading
/// reads it true where it would read that constraint, never false. A conjunction of nodes is one alternative of atoms,
/// not the product of what they stand for. The nodes are not choices of a history. Beside them, constraints held as
/// they are. A class, as every copy of one `ContainmentReader` defines into one set.
final class TruthDefinitions {
    // MARK: - Property
    private let table: PointTable
    /// By name, the nodes made with one.
    private var nodes: [[String]: Int] = [:]
    /// The names of the constraints held.
    private var held: Set<[String]> = []
    /// The constraints held.
    private var constraintsHeld: Set<TimeConstraint> = []
    private var definitions: [TimeConstraint] = []
    /// The nodes named whose constraints are not read yet, in the order named.
    private var pending: [(node: Int, constraint: () -> TimeConstraint)] = []
    /// Whether the constraints of the nodes named are being read.
    private var isDefining = false
    
    /// The constraints that define the nodes, and those held, in the order made.
    var constraints: [TimeConstraint] {
        definitions
    }
    
    // MARK: - Initializer
    init(table: PointTable) {
        self.table = table
    }
    
    // MARK: - Public
    /// The constraint, where the search makes no choice to meet it; otherwise a node of its own that stands for it.
    func truth(of constraint: TimeConstraint) -> TimeConstraint {
        guard constraint.hasChoice else { return constraint }
        
        let node = table.makeNode()
        define(node, as: constraint)
        
        return ChoiceTable.truth(of: node, isNegated: false)
    }
    
    /// The node named `name`, made the first time it is read and standing for what `constraint` gives. The constraint
    /// is read once the reading in progress is done, so a reading of it that comes back to the node reads the node, and
    /// the readings a node leads to are read one after another, never inside each other.
    func truth(named name: [String], of constraint: @escaping () -> TimeConstraint) -> TimeConstraint {
        if let node = nodes[name] {
            return ChoiceTable.truth(of: node, isNegated: false)
        }
        
        let node = table.makeNode()
        nodes[name] = node
        pending.append((node: node, constraint: constraint))
        guard !isDefining else { return ChoiceTable.truth(of: node, isNegated: false) }
        
        isDefining = true
        var next = pending.startIndex
        while next < pending.endIndex {
            let entry = pending[next]
            next += 1
            define(entry.node, as: entry.constraint())
        }
        pending.removeAll()
        isDefining = false
        
        return ChoiceTable.truth(of: node, isNegated: false)
    }
    
    /// Holds each of `constraints` wherever the reading holds, once for `name`, whatever their nodes stand for; read
    /// once. One held before is not held again: what a position meets holds what the positions it reads meet too.
    func hold(_ constraints: @autoclosure () -> [TimeConstraint], named name: [String]) {
        guard held.insert(name).inserted else { return }
        
        for constraint in constraints() where !constraint.isAlways && constraintsHeld.insert(constraint).inserted {
            definitions.append(constraint)
        }
    }
    
    /// The constraints that `define` adds, those of the nodes and of what it holds that are here already left out.
    func constraints(addedBy define: () -> Void) -> [TimeConstraint] {
        let count = definitions.count
        define()
        
        return Array(definitions[count...])
    }
    
    /// Defines the node, one made elsewhere, by the constraint it stands for.
    func define(_ node: Int, as constraint: TimeConstraint) {
        let formula = ChoiceTable.truth(of: node, isNegated: true).or(constraint).formula
        // Where the constraint always holds, so does the definition, which is then no disjunction.
        guard case .disjunction = formula else {
            definitions.append(TimeConstraint(formula: formula))
            
            return
        }
        
        definitions.append(TimeConstraint(formula: formula, defined: [node]))
    }
    
    // MARK: - Private
}
