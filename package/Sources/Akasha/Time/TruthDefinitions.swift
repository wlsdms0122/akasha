//
//  TruthDefinitions.swift
//  Akasha
//

/// Truth nodes that stand for constraints within one reading (Tseitin's definitional encoding, in Plaisted-Greenbaum's
/// one-sided form): a node is false or what it stands for holds, and a reading reads it true alone, one alternative of
/// atoms. The nodes are not choices of a history. A **grounded** node never rests on itself: true is any number above
/// 0, and in the constraint of another grounded node it is read below that one. Beside the nodes, constraints held as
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
    private var pending: [(node: Int, isGrounded: Bool, constraint: () -> TimeConstraint)] = []
    /// Whether the constraints of the nodes named are being read.
    private var isDefining = false
    /// The grounded node whose constraint is being read; `nil` outside one.
    private var grounding: Int?
    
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
    
    /// A node of its own that stands for every one of `nodes`, which other readings may read too, being true, or,
    /// negated, false. It defines them beside itself, as they stand for no choice of a history either.
    func truth(of nodes: [Int], isNegated: Bool) -> TimeConstraint {
        let node = table.makeNode()
        let values = nodes.reduce(TimeConstraint.always) { result, value in
            result.and(ChoiceTable.truth(of: value, isNegated: isNegated))
        }
        let formula = ChoiceTable.truth(of: node, isNegated: true).or(values).formula
        definitions.append(TimeConstraint(formula: formula, defined: [node] + nodes))
        
        return ChoiceTable.truth(of: node, isNegated: false)
    }
    
    /// The node named `name`, made the first time it is read and standing for what `constraint` gives. The constraint
    /// is read once the reading in progress is done, so a reading of it that comes back to the node reads the node, and
    /// the readings a node leads to are read one after another, never inside each other.
    func truth(
        named name: [String],
        isGrounded: Bool = false,
        of constraint: @escaping () -> TimeConstraint
    ) -> TimeConstraint {
        if let node = nodes[name] {
            return truth(of: node, isGrounded: isGrounded)
        }
        
        let node = table.makeNode()
        nodes[name] = node
        pending.append((node: node, isGrounded: isGrounded, constraint: constraint))
        guard !isDefining else { return truth(of: node, isGrounded: isGrounded) }
        
        isDefining = true
        var next = pending.startIndex
        while next < pending.endIndex {
            let entry = pending[next]
            next += 1
            define(entry.node, isGrounded: entry.isGrounded, as: entry.constraint)
        }
        pending.removeAll()
        isDefining = false
        
        return truth(of: node, isGrounded: isGrounded)
    }
    
    /// That the node is true, and, of a grounded one read in the constraint of another, that it lies below that one.
    func truth(of node: Int, isGrounded: Bool) -> TimeConstraint {
        let truth = ChoiceTable.truth(of: node, isNegated: false)
        guard isGrounded, let grounding else { return truth }
        
        let below = TimeAtom.difference(from: grounding, to: node, most: Bound(0, isStrict: true))
        
        return truth.and(TimeConstraint([below]))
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
    
    /// Defines the node by the constraint it stands for, read as that of a grounded node where it is one.
    func define(_ node: Int, isGrounded: Bool, as constraint: () -> TimeConstraint) {
        let outer = grounding
        grounding = isGrounded ? node : nil
        let constraint = constraint()
        grounding = outer
        
        define(node, as: constraint)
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
