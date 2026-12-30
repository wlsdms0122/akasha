//
//  ChoiceElimination.swift
//  Akasha
//

/// The choices of a network that the places of nodes they do not decide can be read without. A choice is idle where one
/// of its children holds in every placement of the rest once nodes of its own are put right: its other atoms follow
/// from the bounds and links outside every choice, and those of its own nodes are differences among these and node 0,
/// which nothing else reads and the bounds tie to no other node.
struct ChoiceElimination {
    // MARK: - Property
    /// Each idle choice in the order found, by its place among the network's, its own nodes and every node it reads: no
    /// choice but those before it reads its own.
    private let idle: [(choice: Int, own: Set<Int>, read: Set<Int>)]
    
    // MARK: - Initializer
    /// Reads `choices` over `network`, settled under the atoms outside every choice.
    init(of choices: [SearchChoice], in network: SettledNetwork) {
        var readers = network.roundedNodes.reduce(into: [Int: Int]()) { $0[$1] = 1 }
        let nodes = choices.map { Set($0.nodes) }
        for read in nodes {
            for node in read {
                readers[node, default: 0] += 1
            }
        }
        
        let isFollowing = Self.following(from: network, for: choices)
        var idle: [(choice: Int, own: Set<Int>, read: Set<Int>)] = []
        var open = Array(choices.indices)
        var isChanged = true
        while isChanged {
            isChanged = false
            for index in open {
                let own = nodes[index].filter { $0 != 0 && readers[$0] == 1 && Self.isApart($0, in: network.matrix) }
                let child = choices[index].disjuncts.lazy.compactMap { child in
                    Self.nodes(placing: child, among: own, in: network.matrix, isFollowing: isFollowing)
                }.first
                guard let child else { continue }
                
                idle.append((choice: index, own: child, read: nodes[index]))
                open.removeAll { $0 == index }
                for node in nodes[index] {
                    readers[node, default: 1] -= 1
                }
                isChanged = true
            }
        }
        self.idle = idle
    }
    
    // MARK: - Public
    /// The places of the choices `nodes` are read without.
    func unneeded(reading nodes: Set<Int>) -> Set<Int> {
        var needed = nodes
        var unneeded: Set<Int> = []
        for (choice, own, read) in idle {
            if own.isDisjoint(with: needed) {
                unneeded.insert(choice)
            } else {
                needed.formUnion(read)
            }
        }
        
        return unneeded
    }
    
    // MARK: - Private
    /// Whether the bounds between the node and every other are those through node 0.
    private static func isApart(_ node: Int, in matrix: DistanceMatrix) -> Bool {
        func isThroughZero(_ from: Int, _ to: Int) -> Bool {
            let through = matrix.most(from: from, to: 0).flatMap { one in
                matrix.most(from: 0, to: to).map { one.adding($0) }
            }
            
            return matrix.most(from: from, to: to) == through
        }
        
        return (1..<matrix.count).allSatisfy { other in
            other == node || isThroughZero(node, other) && isThroughZero(other, node)
        }
    }
    
    /// Whether a link of the choices holds in every real placement of the network's bounds and links, read over one
    /// relaxation made where the first is asked for.
    private static func following(
        from network: SettledNetwork,
        for choices: [SearchChoice]
    ) -> (DifferenceLink) -> Bool {
        let links = choices.flatMap(\.disjuncts).flatMap(\.atoms).filter(\.isLink)
        let nodes = links.flatMap(\.nodes)
        var relaxation: LinearRelaxation?
        
        return { link in
            var read = relaxation ?? LinearRelaxation(of: network, reading: nodes, from: network.realPlacement)
            relaxation = nil
            defer { relaxation = read }
            
            return read.entails(link)
        }
    }
    
    /// The nodes of `own` that the child puts right wherever the rest lie, the rest of it following from the bounds and
    /// links; `nil` where it may fail.
    private static func nodes(
        placing child: TimeFormula,
        among own: Set<Int>,
        in matrix: DistanceMatrix,
        isFollowing: (DifferenceLink) -> Bool
    ) -> Set<Int>? {
        let (atoms, disjunctions) = child.conjuncts()
        guard disjunctions.isEmpty else { return nil }
        
        var placing: [TimeAtom] = []
        var links: [DifferenceLink] = []
        for atom in atoms where !ComponentNetwork.isMet(.atom(atom), in: matrix) {
            switch atom {
            case let .link(link):
                links.append(link)
                
            case .difference where atom.nodes.allSatisfy({ $0 == 0 || own.contains($0) }):
                placing.append(atom)
                
            case .difference, .alignment, .step, .never, .unknown:
                return nil
            }
        }
        let nodes = Set(placing.flatMap(\.nodes)).subtracting([0])
        let read = [0] + nodes.sorted()
        let numbers = Dictionary(uniqueKeysWithValues: read.enumerated().map { ($0.element, $0.offset) })
        let placed = SettledNetwork(count: read.count).holding(matrix.projected(onto: read))
        guard placed.settled(placing.map { $0.renumbered(numbers) }) != nil, links.allSatisfy(isFollowing) else {
            return nil
        }
        
        return nodes
    }
}
