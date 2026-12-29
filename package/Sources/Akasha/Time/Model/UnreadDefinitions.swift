//
//  UnreadDefinitions.swift
//  Akasha
//

/// The groups of definitions a network leaves out as nothing it holds reads them (`DefinitionSweep`), by the nodes they
/// define, for the constraints added to it that do.
struct UnreadDefinitions {
    // MARK: - Property
    private var groups: [[TimeConstraint]] = []
    /// By node, the number of the last group that defines it.
    private var places: [Int: Int] = [:]
    
    // MARK: - Initializer
    // MARK: - Public
    /// The constraints of each group that `constraints`, or those of another group so read, read a node of, but one
    /// that `isHeld` tells the network has taken up since.
    func definitions(readBy constraints: [TimeConstraint], isHeld: (Int) -> Bool) -> [TimeConstraint] {
        guard !groups.isEmpty else { return [] }
        
        var found: [TimeConstraint] = []
        var taken: Set<Int> = []
        var nodes = constraints.flatMap(\.nodes)
        while let node = nodes.popLast() {
            guard let group = places[node], !isHeld(node), taken.insert(group).inserted else { continue }
            
            found += groups[group]
            nodes += groups[group].flatMap(\.nodes)
        }
        
        return found
    }
    
    /// These with the groups `added` in their place where both define a node.
    func adding(_ added: [(nodes: [Int], constraints: [TimeConstraint])]) -> UnreadDefinitions {
        var result = self
        for (nodes, constraints) in added {
            for node in nodes {
                result.places[node] = result.groups.count
            }
            result.groups.append(constraints)
        }
        
        return result
    }
    
    // MARK: - Private
}
