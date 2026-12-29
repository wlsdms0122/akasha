//
//  DefinitionSweep.swift
//  Akasha
//

/// The constraints a search needs of those given: all but the definitions nothing reads. The nodes that constraints
/// define (`TimeConstraint.defined`) fall into groups, two of one where an atom outside every disjunction or a first
/// child reads both. A group is left out with its constraints where no other constraint kept reads it and its own
/// atoms and first children hold together: every placement of the rest then extends to it.
struct DefinitionSweep {
    // MARK: - Property
    /// The constraints kept, in the order given.
    let kept: [TimeConstraint]
    /// Each group left out: its nodes and its constraints.
    let leftOut: [(nodes: [Int], constraints: [TimeConstraint])]
    
    // MARK: - Initializer
    /// Sweeps the constraints, which define the nodes `defined`; one that `isHeld` tells is read elsewhere is kept.
    init(_ constraints: [TimeConstraint], defining defined: Set<Int>, isHeld: (Int) -> Bool) {
        let free = defined.filter { $0 != 0 && !isHeld($0) }
        guard !free.isEmpty else {
            self.kept = constraints
            self.leftOut = []
            
            return
        }
        
        // Each node's representative in its group.
        var parents: [Int: Int] = [:]
        func root(_ node: Int) -> Int {
            var node = node
            while let parent = parents[node] {
                parents[node] = parents[parent] ?? parent
                node = parent
            }
            
            return node
        }
        // By constraint, the differences that hold it by the nodes of one group alone; `nil` where there are none.
        let defaults = constraints.map { Self.differences(defining: $0, among: free) }
        for differences in defaults {
            let nodes = (differences ?? []).flatMap(\.nodes).filter { $0 != 0 }
            for node in nodes.dropFirst() where root(node) != root(nodes[0]) {
                parents[root(node)] = root(nodes[0])
            }
        }
        
        var groups: [Int: (members: [Int], differences: [TimeAtom])] = [:]
        var reached: [Int] = []
        for (index, differences) in defaults.enumerated() {
            guard let differences, let node = differences.flatMap(\.nodes).first(where: { $0 != 0 }) else {
                reached += constraints[index].nodes
                continue
            }
            
            groups[root(node), default: (members: [], differences: [])].members.append(index)
            groups[root(node)]?.differences += differences
        }
        for (node, group) in groups where !Self.areMet(group.differences) {
            reached.append(node)
        }
        
        var isKept = defaults.map { $0 == nil }
        while let node = reached.popLast() {
            guard node != 0, let group = groups.removeValue(forKey: root(node)) else { continue }
            
            for index in group.members {
                isKept[index] = true
                reached += constraints[index].nodes
            }
        }
        
        self.kept = zip(constraints, isKept).filter(\.1).map(\.0)
        self.leftOut = groups.values.sorted { $0.members[0] < $1.members[0] }.map { group in
            let nodes = Set(group.differences.flatMap(\.nodes)).subtracting([0])
            
            return (nodes: nodes.sorted(), constraints: group.members.map { constraints[$0] })
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The differences that hold the constraint by nodes of `free` and node 0 alone: those of a definition's first
    /// child, or of a constraint that makes no choice; `nil` where it reads another node, none of `free` or more than
    /// differences.
    private static func differences(defining constraint: TimeConstraint, among free: Set<Int>) -> [TimeAtom]? {
        var formula = constraint.formula
        if !constraint.defined.isEmpty, case let .disjunction(disjuncts) = formula, let first = disjuncts.first {
            formula = first
        }
        let (atoms, disjunctions) = formula.conjuncts()
        guard
            disjunctions.isEmpty,
            atoms.allSatisfy({ $0.isDifference && $0.nodes.allSatisfy { $0 == 0 || free.contains($0) } }),
            atoms.contains(where: { $0.nodes.contains { $0 != 0 } })
        else {
            return nil
        }
        
        return atoms
    }
    
    /// Whether some placement meets the differences: the shortest paths over them settle, as no cycle is below zero
    /// (Bellman-Ford). A strict bound counts as less by one of the least steps there are.
    private static func areMet(_ differences: [TimeAtom]) -> Bool {
        var places: [Int: (value: BigInteger, strict: Int)] = [:]
        for atom in differences {
            for node in atom.nodes {
                places[node] = (value: 0, strict: 0)
            }
        }
        for _ in 0...places.count {
            var isSettled = true
            for case let .difference(from, to, most) in differences {
                guard let start = places[from], let end = places[to] else { continue }
                
                let reached = (value: start.value + most.value, strict: start.strict - (most.isStrict ? 1 : 0))
                if reached.value < end.value || reached.value == end.value && reached.strict < end.strict {
                    places[to] = reached
                    isSettled = false
                }
            }
            guard !isSettled else { return true }
        }
        
        return false
    }
}
