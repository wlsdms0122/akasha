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
    /// alternative may tie them.
    func holding(_ restriction: SolutionRestriction) -> Solutions {
        guard !isEmpty else { return self }
        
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
    
    /// How far the node lies after node 0 in each network whose distances together hold every solution's: the
    /// solutions of its component where every one is found, or else its outer networks, the limit its search stopped
    /// at recorded. A node in no component lies anywhere.
    func bounding(of node: Int) -> [DistanceRange] {
        guard !isEmpty else { return [] }
        guard let place = nodes.place(of: node) else {
            return [node == 0 ? DistanceRange(least: Bound(0), most: Bound(0)) : DistanceRange(least: nil, most: nil)]
        }
        
        return parts[place.component].bounding.map { $0.distance(from: 0, to: place.node) }
    }
    
    // MARK: - Private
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
        let start = base.map { parts[$0].network }
            ?? ComponentNetwork(nodeCount: 1, fixed: [], choices: [], defined: [])
        let network = start.joining(
            others.map { (network: parts[$0].network, numbers: numbering($0)) },
            nodes: members.count - start.nodeCount,
            fixed: [],
            choices: [],
            defined: []
        )
        let own = base.map { [(solutions: parts[$0], numbers: numbering($0))] }
            ?? [(solutions: ComponentSolutions(found: [SettledNetwork(count: 1)], network: start), numbers: [0])]
        let solutions = ComponentSolutions.joining(
            own + others.map { (solutions: parts[$0], numbers: numbering($0)) },
            into: network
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
