//
//  FixedBounds.swift
//  Akasha
//

/// The bounds of atoms outside every disjunction, settled per group of the nodes they join, groups that share node 0
/// alone: a path from a node of one group to a node of another passes node 0, so the most the one lies before the
/// other is the most it lies before node 0 and the other after it. A node no atom reads is bounded by none.
struct FixedBounds: DistanceBounds {
    // MARK: - Property
    /// For each node, its group and its number there; `nil` for node 0 and a node in none.
    private var places: [(group: Int, node: Int)?]
    /// Each group's nodes by their number there, node 0 first, and its network; a group joined into another holds node
    /// 0 alone.
    private var groups: [(nodes: [Int], network: SettledNetwork)]
    
    // MARK: - Initializer
    /// The bounds of the networks `held` gives, each with its nodes by their number there, node 0 first, that share
    /// node 0 alone, with the atoms settled onto them; `nil` where no placement is left.
    init?(nodeCount: Int, held: [(nodes: [Int], network: SettledNetwork)], atoms: [TimeAtom]) {
        var places = [(group: Int, node: Int)?](repeating: nil, count: nodeCount)
        for (group, part) in held.enumerated() {
            for (number, node) in part.nodes.enumerated() where node != 0 {
                places[node] = (group: group, node: number)
            }
        }
        self.places = places
        self.groups = held
        guard settle(atoms) else { return nil }
    }
    
    // MARK: - Public
    func most(from: Int, to: Int) -> Bound? {
        guard from != to else { return Bound(0) }
        
        let start = from == 0 ? nil : places[from]
        let end = to == 0 ? nil : places[to]
        if let start, let end, start.group == end.group {
            return groups[start.group].network.matrix.most(from: start.node, to: end.node)
        }
        
        let head = from == 0 ? Bound(0) : start.flatMap { groups[$0.group].network.matrix.most(from: $0.node, to: 0) }
        let tail = to == 0 ? Bound(0) : end.flatMap { groups[$0.group].network.matrix.most(from: 0, to: $0.node) }
        guard let head, let tail else { return nil }
        
        return Self.sum(head, tail)
    }
    
    /// Settles the atoms, each joining the groups of the nodes it reads into one, as `SettledNetwork(count:joining:)`
    /// joins their networks. `false` where no placement is left, with the bounds then part settled.
    mutating func settle(_ atoms: [TimeAtom]) -> Bool {
        // A node no group holds starts a group of its own.
        for atom in atoms {
            for node in atom.nodes where node != 0 && places[node] == nil {
                places[node] = (group: groups.count, node: 1)
                groups.append((nodes: [0, node], network: SettledNetwork(count: 2)))
            }
        }
        // Each group's representative, and the group each atom joins; `nil` for an atom that reads no node but node 0.
        var parents = Array(groups.indices)
        func root(_ group: Int) -> Int {
            var group = group
            while parents[group] != group {
                parents[group] = parents[parents[group]]
                group = parents[group]
            }
            
            return group
        }
        var ground: [TimeAtom] = []
        var joined: [(atom: TimeAtom, group: Int)] = []
        for atom in atoms {
            let read = atom.nodes.compactMap { $0 == 0 ? nil : places[$0]?.group }
            guard let first = read.first else {
                ground.append(atom)
                continue
            }
            
            for group in read.dropFirst() where root(group) != root(first) {
                parents[root(group)] = root(first)
            }
            joined.append((atom: atom, group: first))
        }
        guard ground.isEmpty || SettledNetwork(count: 1).settled(ground) != nil else { return false }
        
        var settling: [Int: (groups: [Int], atoms: [TimeAtom])] = [:]
        for (_, group) in joined {
            settling[root(group)] = (groups: [], atoms: [])
        }
        for group in groups.indices where settling[root(group)] != nil {
            settling[root(group)]?.groups.append(group)
        }
        for (atom, group) in joined {
            settling[root(group)]?.atoms.append(atom)
        }
        for (_, part) in settling {
            let target = join(part.groups)
            let nodes = groups[target].nodes
            let numbers = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.element, $0.offset) })
            guard groups[target].network.settle(part.atoms.map { $0.renumbered(numbers) }) else { return false }
        }
        
        return true
    }
    
    // MARK: - Private
    /// Joins the groups into the first, its nodes first and the others' next in order, and gives the first.
    private mutating func join(_ joined: [Int]) -> Int {
        let target = joined[0]
        guard joined.count > 1 else { return target }
        
        var nodes = [0]
        var parts: [(network: SettledNetwork, nodes: [Int])] = []
        for group in joined {
            let part = groups[group]
            let numbers = [0] + part.nodes.dropFirst().indices.map { nodes.count + $0 - 1 }
            nodes += part.nodes.dropFirst()
            parts.append((network: part.network, nodes: numbers))
            groups[group] = (nodes: [0], network: SettledNetwork(count: 1))
        }
        for (number, node) in nodes.enumerated() where node != 0 {
            places[node] = (group: target, node: number)
        }
        groups[target] = (nodes: nodes, network: SettledNetwork(count: nodes.count, joining: parts))
        
        return target
    }
}
