//
//  Solutions.swift
//  Akasha
//

/// The solutions of a network, held by component: every solution is one of each component's solutions with one of
/// every other's, as each meets its constraints with node 0 at 0 whatever the others do. A read is done over the
/// components the nodes it reads lie in: a distance between two components is how far the one node lies after node 0
/// less how far the other does, each anywhere within its range.
struct Solutions {
    // MARK: - Property
    private let nodes: ComponentNodes
    /// For each component, its solutions.
    private let parts: [ComponentSolutions]
    
    /// Whether no solution is held: some component holds none.
    var isEmpty: Bool {
        parts.contains(where: \.isEmpty)
    }
    
    // MARK: - Initializer
    init(nodes: ComponentNodes, parts: [ComponentSolutions]) {
        self.nodes = nodes
        self.parts = parts
    }
    
    // MARK: - Public
    /// The solutions of a network of `nodeCount` nodes that has none.
    static func none(nodeCount: Int) -> Solutions {
        let origin = ComponentNetwork(nodeCount: 1, fixed: [.never], choices: [], defined: [])
        
        return Solutions(
            nodes: ComponentNodes(members: [[0]], nodeCount: nodeCount),
            parts: [ComponentSolutions(found: [], network: origin)]
        )
    }
    
    /// Whether a constraint of the networks reads the node: one none reads lies anywhere in every solution.
    func reads(_ node: Int) -> Bool {
        node == 0 || nodes.place(of: node) != nil
    }
    
    /// How far the node `to` lies after the node `from` over every solution; `nil` where none is held. A node in no
    /// component lies anywhere.
    func distance(from: Int, to: Int) -> DistanceRange? {
        guard !isEmpty else { return nil }
        guard from != to else { return DistanceRange(least: Bound(0), most: Bound(0)) }
        guard [from, to].allSatisfy({ $0 == 0 || nodes.place(of: $0) != nil }) else {
            return DistanceRange(least: nil, most: nil)
        }
        
        let start = nodes.place(of: from)
        let end = nodes.place(of: to)
        guard let start, let end, start.component != end.component else {
            let component = (start ?? end)?.component ?? 0
            
            return parts[component].distance(from: start?.node ?? 0, to: end?.node ?? 0)
        }
        guard
            let after = parts[end.component].distance(from: 0, to: end.node),
            let before = parts[start.component].distance(from: 0, to: start.node)
        else {
            return nil
        }
        
        return after.subtracting(before)
    }
    
    /// Whether some solution is found in which the node `to` lies not before the node `start` and less than `length`
    /// after the node `from`. Where `to` lies in another component than those two, whatever they do, it is first held
    /// at each end of its range, which some solution reaches or comes as near to as is asked, so that their component
    /// alone is read. A component whose search for the solutions was cut tells none.
    func reaches(_ to: Int, notBefore start: Int, within length: BigInteger, of from: Int) -> Bool {
        func isHeld(_ atoms: [TimeAtom]) -> Bool {
            let read = nodes.components(holding: atoms.flatMap(\.nodes))
            guard read.allSatisfy({ parts[$0].cut == nil }) else { return false }
            
            return !holding(SolutionRestriction([atoms])).isEmpty
        }
        
        let component = nodes.place(of: to)?.component
        if let component, !nodes.components(holding: [from, start]).contains(component) {
            let range = distance(from: 0, to: to)
            if let most = range?.most, isHeld([
                .difference(from: 0, to: start, most: most),
                .difference(from: from, to: 0, most: Bound(length - most.value, isStrict: !most.isStrict))
            ]) {
                return true
            }
            if let least = range?.least, isHeld([
                .difference(from: 0, to: start, most: Bound(least.value)),
                .difference(from: from, to: 0, most: Bound(length - least.value, isStrict: true))
            ]) {
                return true
            }
        }
        
        return isHeld([
            .difference(from: to, to: start, most: Bound(0)),
            .difference(from: from, to: to, most: Bound(length, isStrict: true))
        ])
    }
    
    /// The solutions, each under the restriction too: the components its atoms read are joined first, as one
    /// alternative may tie them, but where it has one alone, none of whose atoms ties two (`holdingApart(_:)`).
    func holding(_ restriction: SolutionRestriction) -> Solutions {
        guard !isEmpty else { return self }
        if let held = holdingApart(restriction) {
            return held
        }
        
        let read = restriction.nodes.filter { $0 != 0 }
        let free = Set(read.filter { nodes.place(of: $0) == nil }).sorted()
        let held = free.isEmpty && nodes.components(holding: read).count <= 1 ? self : joining(read)
        guard let component = held.nodes.components(holding: read).first else {
            let isMet = !restriction.restricting(SettledNetwork(count: 1)).isEmpty
            
            return isMet ? held : Solutions.none(nodeCount: nodes.nodeCount)
        }
        
        var parts = held.parts
        parts[component] = parts[component].holding(restriction.renumbered(held.nodes.numbers(in: component)))
        
        return Solutions(nodes: held.nodes, parts: parts)
    }
    
    /// The solutions of the networks with the constraints added, each under its restriction too: the components they
    /// read are joined first, as one constraint may tie them, with each node they read in none, which they alone read.
    func adding(_ constraints: [TimeConstraint]) -> Solutions {
        guard !isEmpty else { return self }
        
        let read = constraints.flatMap { $0.nodes + $0.defined }.filter { $0 != 0 }
        let free = read.filter { nodes.place(of: $0) == nil }
        let held = free.isEmpty && nodes.components(holding: read).count <= 1 ? self : joining(read)
        guard let component = held.nodes.components(holding: read).first else {
            let (atoms, choices) = ComponentNetwork.split(constraints)
            let origin = ComponentNetwork(nodeCount: 1, fixed: atoms, choices: choices, defined: [])
            
            return origin.solutions().isEmpty ? Solutions.none(nodeCount: nodes.nodeCount) : held
        }
        
        let numbers = held.nodes.numbers(in: component)
        var parts = held.parts
        parts[component] = parts[component].adding(constraints.map { $0.renumbered(numbers) })
        
        return Solutions(nodes: held.nodes, parts: parts)
    }
    
    /// The solutions as they place `nodes` alone, to be read at these and at nodes placed by them. A component whose
    /// search for the solutions was cut is held whole.
    func read(at nodes: [Int]) -> Solutions {
        guard !isEmpty else { return self }
        
        var members: [[Int]] = []
        var parts: [ComponentSolutions] = []
        for component in self.nodes.components(holding: nodes) {
            let held = self.nodes.members[component]
            let places = nodes.compactMap { self.nodes.place(of: $0) }.filter { $0.component == component }
            let read = self.parts[component].read(at: places.map(\.node))
            members.append(read.map { read in read.nodes.map { held[$0] } } ?? held)
            parts.append(read?.solutions ?? self.parts[component])
        }
        
        return Solutions(nodes: ComponentNodes(members: members, nodeCount: self.nodes.nodeCount), parts: parts)
    }
    
    /// The same solutions with nodes no constraint reads placed by `atoms`, which some placement of them meets in each.
    func placing(_ atoms: [TimeAtom]) -> Solutions {
        guard !isEmpty, !atoms.isEmpty else { return self }
        
        let read = atoms.flatMap(\.nodes).filter { $0 != 0 }
        let held = joining(read)
        guard let component = held.nodes.components(holding: read).first else { return self }
        
        let numbers = held.nodes.numbers(in: component)
        var parts = held.parts
        parts[component] = parts[component].placing(atoms.map { $0.renumbered(numbers) })
        
        return Solutions(nodes: held.nodes, parts: parts)
    }
    
    /// Each solution found over the components holding `nodes`, one of each component's with one of every other's, with
    /// every node numbered as in the network: every solution where no search was cut. `nil` where they number more
    /// than the `solutions` limit, which is then recorded.
    func found(over nodes: [Int]) -> [DistanceMatrix]? {
        guard !isEmpty else { return [] }
        
        var ways: [[(matrix: DistanceMatrix, nodes: [Int])]] = [[]]
        for component in self.nodes.components(holding: nodes) {
            let count = ways.count.multipliedReportingOverflow(by: parts[component].found.count)
            guard !count.overflow, ResourceLimits.current.allows(count.partialValue, within: .solutions) else {
                return nil
            }
            
            let members = self.nodes.members[component]
            ways = ways.flatMap { way in parts[component].found.map { way + [(matrix: $0.matrix, nodes: members)] } }
        }
        
        return ways.map { DistanceMatrix(count: self.nodes.nodeCount, joining: $0) }
    }
    
    // MARK: - Private
    /// The solutions under a restriction of one alternative, each component held to the atoms that read it alone, and
    /// the nodes no constraint reads, made a component, to those that read these alone, where every other atom holds in
    /// each solution already; `nil` where one does not, and for any other restriction.
    private func holdingApart(_ restriction: SolutionRestriction) -> Solutions? {
        guard let atoms = restriction.conjunction else { return nil }
        
        var held: [Int: [TimeAtom]] = [:]
        var free: [TimeAtom] = []
        for atom in atoms {
            let components = nodes.components(holding: atom.nodes)
            let unplaced = atom.nodes.filter { $0 != 0 && nodes.place(of: $0) == nil }
            if components.count == 1, unplaced.isEmpty {
                held[components[0], default: []].append(atom)
                continue
            }
            if components.isEmpty, !unplaced.isEmpty {
                free.append(atom)
                continue
            }
            guard
                case let .difference(from, to, most) = atom,
                let reached = distance(from: from, to: to)?.most,
                !most.isTighter(than: reached)
            else {
                return nil
            }
        }
        
        let read = free.flatMap(\.nodes).filter { $0 != 0 }
        let base = free.isEmpty ? self : joining(read)
        for component in base.nodes.components(holding: read) {
            held[component] = free
        }
        var parts = base.parts
        let nodes = base.nodes
        for (component, atoms) in held {
            let numbers = nodes.numbers(in: component)
            parts[component] = parts[component].holding(SolutionRestriction([atoms]).renumbered(numbers))
        }
        
        return Solutions(nodes: nodes, parts: parts)
    }
    
    /// The same solutions with the components holding `read`, and each node of it in none, joined into one, numbered
    /// after the largest of them, whose nodes keep their numbers; a node of `read` past the count grows it.
    private func joining(_ read: [Int]) -> Solutions {
        let joined = nodes.components(holding: read)
        let free = Set(read.filter { nodes.place(of: $0) == nil }).sorted()
        let nodeCount = max(nodes.nodeCount, (free.last ?? 0) + 1)
        let base = joined.max { nodes.members[$0].count < nodes.members[$1].count }
        let others = joined.filter { $0 != base }
        let members = (base.map { nodes.members[$0] } ?? [0])
            + others.flatMap { nodes.members[$0].dropFirst() }
            + free
        let numbers = Dictionary(uniqueKeysWithValues: members.enumerated().map { ($0.element, $0.offset) })
        let numbering: (Int) -> [Int] = { component in self.nodes.members[component].map { numbers[$0] ?? 0 } }
        let start = base.map { parts[$0] } ?? ComponentSolutions(
            found: [SettledNetwork(count: 1)],
            network: ComponentNetwork(nodeCount: 1, fixed: [], choices: [], defined: [])
        )
        let solutions = ComponentSolutions.joining(
            [(solutions: start, numbers: base.map(numbering) ?? [0])]
                + others.map { (solutions: parts[$0], numbers: numbering($0)) },
            into: start.network.joining(
                others.map { (network: parts[$0].network, numbers: numbering($0)) },
                nodes: members.count - start.network.nodeCount,
                fixed: [],
                choices: [],
                defined: []
            ),
            nodeCount: members.count
        )
        
        let kept = parts.indices.filter { !joined.contains($0) }
        
        return Solutions(
            nodes: ComponentNodes(
                members: kept.map { nodes.members[$0] } + [members],
                nodeCount: nodeCount
            ),
            parts: kept.map { parts[$0] } + [solutions]
        )
    }
}
