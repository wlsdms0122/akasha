//
//  TimeNetwork.swift
//  Akasha
//

/// The placements a set of time constraints allows, held by component. Every atom reads where its nodes lie after node
/// 0, so an atom, or a choice with every atom of its children, joins the nodes other than node 0 that it reads, and the
/// nodes so joined make a component, its network a `ComponentNetwork`. A placement of each component, node 0 at 0 in
/// each, meets every constraint with any of every other's, so each component is searched on its own, and a component
/// the constraints added to a network do not reach is searched once for both.
struct TimeNetwork {
    // MARK: - Property
    let nodeCount: Int
    private let nodes: ComponentNodes
    /// For each component, its network.
    private let components: [ComponentNetwork]
    /// The definitions no constraint reads (`DefinitionSweep`), which constraints added may.
    private let unread: UnreadDefinitions
    
    /// Whether a placement is found, none is left, the search stops before either, or the network it settles leaves
    /// no placement found, as `SearchOutcome(allOf:)` joins the components'.
    var outcome: SearchOutcome {
        var outcomes: [SearchOutcome] = []
        for component in components {
            let outcome = component.outcome
            guard outcome != .empty else { return .empty }
            
            outcomes.append(outcome)
        }
        
        return SearchOutcome(allOf: outcomes)
    }
    
    /// Whether a placement may be left: a search stopped at the `visits` limit, or a network settled, counts as leaving
    /// one.
    var hasHistory: Bool {
        components.allSatisfy(\.hasHistory)
    }
    
    /// The projection of each component; `nil` for one whose atoms outside every disjunction leave no placement.
    var projections: [ComponentProjection?] {
        components.map { ComponentProjection(of: $0) }
    }
    
    // MARK: - Initializer
    init(nodeCount: Int, constraints: [TimeConstraint]) {
        let empty = TimeNetwork(
            nodeCount: nodeCount,
            nodes: ComponentNodes(members: [], nodeCount: nodeCount),
            components: [],
            unread: UnreadDefinitions()
        )
        self = empty.joining(constraints, nodeCount: nodeCount)
    }
    
    /// The network of separate components, their nodes numbered one component after another, node 0 being 0 in each,
    /// with any node up to `nodeCount` in none.
    init(nodeCount: Int, components: [ComponentNetwork]) {
        var count = 1
        let members = components.map { component in
            defer { count += component.nodeCount - 1 }
            
            return [0] + (count..<count + component.nodeCount - 1)
        }
        
        self.init(
            nodeCount: nodeCount,
            nodes: ComponentNodes(members: members, nodeCount: nodeCount),
            components: components,
            unread: UnreadDefinitions()
        )
    }
    
    private init(
        nodeCount: Int,
        nodes: ComponentNodes,
        components: [ComponentNetwork],
        unread: UnreadDefinitions
    ) {
        self.nodeCount = nodeCount
        self.nodes = nodes
        self.components = components
        self.unread = unread
    }
    
    // MARK: - Public
    /// The network under each choice of children that leaves a placement, held by component
    /// (`ComponentNetwork.solutions()`).
    func solutions() -> Solutions {
        var parts: [ComponentSolutions] = []
        for component in components {
            let solutions = component.solutions()
            guard !solutions.isEmpty else { return Solutions.none(nodeCount: nodeCount) }
            
            parts.append(solutions)
        }
        
        return Solutions(nodes: nodes, parts: parts)
    }
    
    /// The solutions with none listed, to read how far a few nodes lie after node 0: each distance is found by searches
    /// of its own (`ComponentNetwork.distance`), however many the solutions are.
    func unlistedSolutions() -> Solutions {
        Solutions(nodes: nodes, parts: components.map { $0.unlistedSolutions() })
    }
    
    /// The solutions, and the outcome of the search for them.
    func searched() -> (solutions: Solutions, outcome: SearchOutcome) {
        var parts: [ComponentSolutions] = []
        var outcomes: [SearchOutcome] = []
        for component in components {
            let (solutions, outcome) = component.searched()
            guard !solutions.isEmpty else { return (solutions: Solutions.none(nodeCount: nodeCount), outcome: outcome) }
            
            parts.append(solutions)
            outcomes.append(outcome)
        }
        
        return (solutions: Solutions(nodes: nodes, parts: parts), outcome: SearchOutcome(allOf: outcomes))
    }
    
    /// Every solution, held by component (`ComponentNetwork.exhaustiveSolutions()`); `nil` where a component's search
    /// finds more than `solutions` of them or stops and no component is left with none.
    func exhaustiveSolutions() -> Solutions? {
        var parts: [ComponentSolutions?] = []
        for component in components {
            let solutions = component.exhaustiveSolutions()
            parts.append(solutions)
            if let solutions, solutions.isEmpty {
                return Solutions.none(nodeCount: nodeCount)
            }
        }
        let found = parts.compactMap { $0 }
        guard found.count == parts.count else { return nil }
        
        return Solutions(nodes: nodes, parts: found)
    }
    
    /// The component that holds the node and its number there, one of the node alone where no constraint reads it, and
    /// the outcome of the others, which every placement of it combines with.
    func component(holding node: Int) -> (network: ComponentNetwork, node: Int, others: SearchOutcome) {
        let place = nodes.place(of: node)
        let others = components.indices.filter { $0 != place?.component }.map { components[$0].outcome }
        let network = place.map { components[$0.component] }
            ?? ComponentNetwork(nodeCount: 2, fixed: [], choices: [], defined: [])
        
        return (network: network, node: place?.node ?? 1, others: SearchOutcome(allOf: others))
    }
    
    /// The outcome of the network with the constraints added, searched over the components they read alone, each
    /// projected by its projection of `projections` onto the nodes they read (`PlacementProblem`), beside the outcome
    /// of every other component. Constraints that read no other node of a component leave a placement added to its
    /// projection exactly where they leave one added to it. Definitions nothing reads are left out (`DefinitionSweep`).
    func outcome(adding constraints: [TimeConstraint], by projections: [ComponentProjection?]) -> SearchOutcome {
        let constraints = swept(constraints).kept
        let reached = nodes.components(holding: constraints.flatMap { $0.nodes + $0.defined })
        var outcomes: [SearchOutcome] = []
        for (index, component) in components.enumerated() where !reached.contains(index) {
            let outcome = component.outcome
            guard outcome != .empty else { return .empty }
            
            outcomes.append(outcome)
        }
        
        let problem = problem(adding: constraints, by: projections)
        outcomes.append(ResourceLimits.current.answer(to: problem))
        
        return SearchOutcome(allOf: outcomes)
    }
    
    /// The bounds between its nodes, read from the projection of each component.
    func bounds(by projections: [ComponentProjection?]) -> NetworkBounds {
        NetworkBounds(nodes: nodes, projections: projections)
    }
    
    /// The search for a placement of the components the constraints read with them added, each component projected by
    /// its projection of `projections` onto the nodes they read. The nodes in no component are numbered after theirs,
    /// those of this network ascending and then the others in the order they are first read, as `adding(_:)` numbers
    /// them.
    func problem(adding constraints: [TimeConstraint], by projections: [ComponentProjection?]) -> PlacementProblem {
        let read = constraints.flatMap { $0.nodes + $0.defined }
        var count = 1
        var numbers: [Int: Int] = [:]
        var parts: [ProjectedComponent] = []
        for component in nodes.components(holding: read) {
            let members = nodes.members[component]
            let places = read.compactMap { nodes.place(of: $0) }.filter { $0.component == component }
            let part = projections[component]?.component(onto: places.map(\.node))
                ?? (nodes: Array(members.indices), component: ProjectedComponent(core: components[component]))
            for node in part.nodes.dropFirst() {
                numbers[members[node]] = count
                count += 1
            }
            parts.append(part.component)
        }
        for node in Set(read.filter { $0 != 0 && $0 < nodeCount && numbers[$0] == nil }).sorted() {
            numbers[node] = count
            count += 1
        }
        var next = count
        for node in read where node >= nodeCount && numbers[node] == nil {
            numbers[node] = next
            next += 1
        }
        
        return PlacementProblem(
            nodeCount: count,
            components: parts,
            constraints: constraints.map { $0.renumbered(numbers) }
        )
    }
    
    /// The network with the constraints added. Nodes from `nodeCount` on are read by the added constraints alone, so
    /// each is numbered after this network's nodes in the order they are first read, and a node none of them reads is
    /// left out, as it is free in every placement. The components they reach are joined into one, settled onto the
    /// largest of them (`ComponentNetwork.adding(nodes:fixed:choices:defined:)`); every other is kept as it is.
    func adding(_ constraints: [TimeConstraint]) -> TimeNetwork {
        let numbers = numbers(of: constraints)
        let added = numbers.isEmpty ? constraints : constraints.map { $0.renumbered(numbers) }
        
        return joining(added, nodeCount: nodeCount + numbers.count)
    }
    
    /// The number `adding(_:)` gives each node from `nodeCount` on that the constraints read: the next after this
    /// network's nodes, in the order they are first read.
    func numbers(of constraints: [TimeConstraint]) -> [Int: Int] {
        var numbers: [Int: Int] = [:]
        for node in constraints.flatMap(\.nodes) where node >= nodeCount && numbers[node] == nil {
            numbers[node] = nodeCount + numbers.count
        }
        
        return numbers
    }
    
    // MARK: - Private
    /// The constraints with the definitions left out before that they read, swept (`DefinitionSweep`), each node of the
    /// components counting as read.
    private func swept(_ constraints: [TimeConstraint]) -> DefinitionSweep {
        let isHeld = { nodes.place(of: $0) != nil }
        let constraints = constraints + unread.definitions(readBy: constraints, isHeld: isHeld)
        
        return DefinitionSweep(constraints, defining: Set(constraints.flatMap(\.defined)), isHeld: isHeld)
    }
    
    /// The network of `count` nodes with the constraints, whose nodes are below `count`, added. Each atom and choice
    /// joins the components of the nodes it reads, and one that reads no node but node 0 the component of node 0 alone,
    /// after what the bounds decide is folded (`folded(_:nodeCount:)`) and the definitions nothing reads are left out.
    private func joining(_ constraints: [TimeConstraint], nodeCount count: Int) -> TimeNetwork {
        let needed = swept(constraints)
        let defined = needed.kept.flatMap(\.defined)
        let fold = folded(ComponentNetwork.split(needed.kept), nodeCount: count)
        guard !fold.isRefuted else {
            return TimeNetwork(
                nodeCount: count,
                nodes: ComponentNodes(members: [[0]], nodeCount: count),
                components: [ComponentNetwork(nodeCount: 1, fixed: [.never], choices: [], defined: [])],
                unread: UnreadDefinitions()
            )
        }
        
        // What folding leaves may read fewer definitions.
        let left = DefinitionSweep(
            fold.atoms.map { TimeConstraint([$0]) } + fold.choices.map(\.constraint),
            defining: Set(defined)
        ) { nodes.place(of: $0) != nil }
        let (atoms, choices) = ComponentNetwork.split(left.kept)
        // Each node's representative; node 0 represents the items that read no other node, as it joins none.
        var parents = Array(0..<count)
        func root(_ node: Int) -> Int {
            var node = node
            while parents[node] != node {
                parents[node] = parents[parents[node]]
                node = parents[node]
            }
            
            return node
        }
        func join(_ read: [Int]) -> Int {
            let read = read.filter { $0 != 0 }
            guard let first = read.first else { return 0 }
            
            for node in read.dropFirst() {
                let (one, other) = (root(first), root(node))
                if one != other {
                    parents[other] = one
                }
            }
            
            return first
        }
        
        let held = nodes.members.map { join($0) }
        let atomNodes = atoms.map { join($0.nodes) }
        let choiceNodes = choices.map { join($0.nodes) }
        
        var groups: [Int: (components: [Int], atoms: [TimeAtom], choices: [SearchChoice], defined: [Int])] = [:]
        var order: [Int] = []
        func group(of node: Int) -> Int {
            let key = root(node)
            if groups[key] == nil {
                groups[key] = (components: [], atoms: [], choices: [], defined: [])
                order.append(key)
            }
            
            return key
        }
        for (component, node) in held.enumerated() {
            groups[group(of: node)]?.components.append(component)
        }
        for (atom, node) in zip(atoms, atomNodes) {
            groups[group(of: node)]?.atoms.append(atom)
        }
        for (choice, node) in zip(choices, choiceNodes) {
            groups[group(of: node)]?.choices.append(choice)
        }
        for node in defined where groups[root(node)] != nil {
            groups[root(node)]?.defined.append(node)
        }
        
        var members: [[Int]] = []
        var networks: [ComponentNetwork] = []
        for key in order {
            guard let group = groups[key] else { continue }
            guard group.components.count != 1 || !group.atoms.isEmpty || !group.choices.isEmpty else {
                members.append(nodes.members[group.components[0]])
                networks.append(components[group.components[0]])
                continue
            }
            
            let (joined, network) = component(of: group, reading: read(group))
            members.append(joined)
            networks.append(network)
        }
        
        return TimeNetwork(
            nodeCount: count,
            nodes: ComponentNodes(members: members, nodeCount: count),
            components: networks,
            unread: unread.adding(needed.leftOut + left.leftOut)
        )
    }
    
    /// The atoms and choices of the constraints added with what the bounds of the atoms and of the components they
    /// read decide folded (`ConstraintFold`), so that an atom that holds or fails in every placement joins no
    /// components. The components' choices are left as they are.
    private func folded(
        _ split: (atoms: [TimeAtom], choices: [SearchChoice]),
        nodeCount count: Int
    ) -> ConstraintFold {
        let read = nodes.components(holding: split.atoms.flatMap(\.nodes) + split.choices.flatMap(\.nodes))
        
        return ConstraintFold(
            atoms: split.atoms,
            choices: split.choices,
            nodeCount: count,
            held: read.map { (nodes: nodes.members[$0], network: components[$0].root) }
        )
    }
    
    /// The nodes the atoms and choices of a group read.
    private func read(
        _ group: (components: [Int], atoms: [TimeAtom], choices: [SearchChoice], defined: [Int])
    ) -> [Int] {
        group.atoms.flatMap(\.nodes) + group.choices.flatMap(\.nodes) + group.defined
    }
    
    /// The nodes and the network of a group's components joined with its atoms, choices and definitions added, numbered
    /// after the largest of the components, whose nodes keep their numbers, the other components' next and the nodes
    /// they hold none of last, in ascending order.
    private func component(
        of group: (components: [Int], atoms: [TimeAtom], choices: [SearchChoice], defined: [Int]),
        reading read: [Int]
    ) -> (members: [Int], network: ComponentNetwork) {
        let base = group.components.max { nodes.members[$0].count < nodes.members[$1].count }
        let others = group.components.filter { $0 != base }
        let held = Set(group.components.flatMap { nodes.members[$0] })
        let members = (base.map { nodes.members[$0] } ?? [0])
            + others.flatMap { nodes.members[$0].dropFirst() }
            + Set(read.filter { $0 != 0 && !held.contains($0) }).sorted()
        let numbers = Dictionary(uniqueKeysWithValues: members.enumerated().map { ($0.element, $0.offset) })
        let fixed = group.atoms.map { $0.renumbered(numbers) }
        let choices = group.choices.map { $0.renumbered(numbers) }
        let defined = group.defined.compactMap { numbers[$0] }
        guard let base else {
            return (
                members: members,
                network: ComponentNetwork(nodeCount: members.count, fixed: fixed, choices: choices, defined: defined)
            )
        }
        
        let network = components[base].joining(
            others.map { other in
                (network: components[other], numbers: nodes.members[other].map { numbers[$0] ?? 0 })
            },
            nodes: members.count - components[base].nodeCount,
            fixed: fixed,
            choices: choices,
            defined: defined
        )
        
        return (members: members, network: network)
    }
}
