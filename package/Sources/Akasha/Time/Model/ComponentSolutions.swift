//
//  ComponentSolutions.swift
//  Akasha
//

/// The solutions of a component's network, each the network under one choice of children that leaves a placement, as a
/// restriction gives it: every one, or, where the search for them stopped at a resource limit, those it found and
/// networks that hold every solution. A distance the found ones do not bound as those networks do is read by witness
/// searches over the network held past its ends.
struct ComponentSolutions {
    // MARK: - Property
    /// The solutions found: every one where `cut` is `nil`.
    var found: [SettledNetwork] {
        listed.value
    }
    
    /// The network searched.
    var network: ComponentNetwork {
        source.value
    }
    
    /// The restriction each of the network's solutions is given.
    let restriction: SolutionRestriction
    /// Where the search stopped before visiting every choice: networks each solution lies within, and the limit the
    /// search stopped at.
    let cut: (outer: [SettledNetwork], limit: ResourceLimit)?
    
    /// The solutions found, listed where they are first read.
    private let listed: Deferred<[SettledNetwork]>
    /// The network searched, made where it is first read.
    private let source: Deferred<ComponentNetwork>
    private let cache = DistanceCache()
    private let eliminations = LinkEliminationCache()
    /// The choices the network is read without, and its solutions without them, whatever restriction these are given.
    private let elimination: Deferred<ChoiceElimination?>
    private let searches: SolutionsCache
    /// The solutions of `searches` under the restriction.
    private let restricted = SolutionsCache()
    
    /// Whether no solution is held: none found where every one is, or none within the outer networks.
    var isEmpty: Bool {
        (cut?.outer ?? found).isEmpty
    }
    
    // MARK: - Initializer
    init(
        found: [SettledNetwork],
        network: @autoclosure @escaping () -> ComponentNetwork,
        restriction: SolutionRestriction = .none,
        cut: (outer: [SettledNetwork], limit: ResourceLimit)? = nil
    ) {
        let source = Deferred(network)
        self.init(
            listed: Deferred { found },
            source: source,
            restriction: restriction,
            cut: cut,
            elimination: Deferred { source.value.choiceElimination() },
            searches: SolutionsCache()
        )
    }
    
    private init(
        listed: Deferred<[SettledNetwork]>,
        source: Deferred<ComponentNetwork>,
        restriction: SolutionRestriction,
        cut: (outer: [SettledNetwork], limit: ResourceLimit)?,
        elimination: Deferred<ChoiceElimination?>,
        searches: SolutionsCache
    ) {
        self.listed = listed
        self.source = source
        self.restriction = restriction
        self.cut = cut
        self.elimination = elimination
        self.searches = searches
    }
    
    // MARK: - Public
    /// How far the node `to` lies after the node `from` over every solution; `nil` where none is held. Where the search
    /// for them was cut, it is read from those without the choices it does not need, where that search is not. Else,
    /// where the found ones do not bound it as the outer networks do and the search for the rest stops, it is the outer
    /// networks' bound as that search drew it in, and the limit it stopped at is recorded.
    func distance(from: Int, to: Int) -> DistanceRange? {
        guard let cut else { return distance(from: from, to: to, over: found, numberedFrom: 0) }
        if let searched = searchedWhole(reading: [from, to]) {
            return searched.distance(from: from, to: to)
        }
        
        let inner = distance(from: from, to: to, over: found, numberedFrom: 0)
        let outer = distance(from: from, to: to, over: cut.outer, numberedFrom: found.count)
        guard let outer, inner != outer else { return inner }
        
        let searched = cache.distance(from: from, to: to) {
            network.distance(from: from, to: to, restricted: restriction, joining: inner, within: outer)
        }
        if let stop = searched.stop {
            ResourceLimits.current.record([stop])
        }
        
        return searched.range
    }
    
    /// The solutions, and the outer networks, each under the restriction too.
    func holding(_ restriction: SolutionRestriction) -> ComponentSolutions {
        ComponentSolutions(
            listed: Deferred { found.flatMap(restriction.restricting) },
            source: source,
            restriction: self.restriction.adding(restriction),
            cut: cut.map { (outer: $0.outer.flatMap(restriction.restricting), limit: $0.limit) },
            elimination: elimination,
            searches: searches
        )
    }
    
    /// The solutions of the network with the constraints, whose nodes are numbered in it, added, each under the
    /// restriction too.
    func adding(_ constraints: [TimeConstraint]) -> ComponentSolutions {
        let (atoms, choices) = ComponentNetwork.split(constraints)
        let defined = constraints.flatMap(\.defined)
        
        let added = network.adding(nodes: 0, fixed: atoms, choices: choices, defined: defined)
        
        return added.solutions().holding(restriction)
    }
    
    /// The solutions, and the outer networks, each settled under `atoms`, which place nodes nothing else reads and
    /// leave each of them a placement.
    func placing(_ atoms: [TimeAtom]) -> ComponentSolutions {
        ComponentSolutions(
            found: found.compactMap { $0.settled(atoms) },
            network: network.adding(nodes: 0, fixed: atoms, choices: [], defined: []),
            restriction: restriction,
            cut: cut.map { (outer: $0.outer.compactMap { $0.settled(atoms) }, limit: $0.limit) }
        )
    }
    
    /// The solutions as they place `nodes` alone, each equal to another once, and the nodes these number, which hold
    /// node 0 and those the links and granules that bear on `nodes` read. Where the search for the solutions was cut,
    /// they are searched for without the choices `nodes` are read without; `nil` where that is cut, too.
    func read(at nodes: [Int]) -> (solutions: ComponentSolutions, nodes: [Int])? {
        guard cut == nil else { return searchedWhole(reading: nodes)?.read(at: nodes) }
        
        let read = found.enumerated().map { index, network in
            network.read(at: nodes, by: eliminations.elimination(of: network, numbered: index))
        }
        let members = read.reduce(into: Set([0] + nodes)) { $0.formUnion($1.roundedNodes) }.sorted()
        let networks = read.reduce(into: [SettledNetwork]()) { networks, network in
            let projected = network.projected(onto: members)
            if !networks.contains(projected) {
                networks.append(projected)
            }
        }
        let solutions = ComponentSolutions(
            found: networks,
            network: ComponentNetwork(nodeCount: members.count, joining: networks)
        )
        
        return (solutions: solutions, nodes: members)
    }
    
    /// The solutions of components joined into `network`, of `nodeCount` nodes, each part's nodes numbered there as
    /// `numbers` gives them by their number in the part: each solution of each part with any of every other's, under
    /// the restrictions of all. Where a part's search stopped, or they number too many (`joined`), they are cut, and
    /// the network without its choices holds them where their outer networks do too.
    static func joining(
        _ parts: [(solutions: ComponentSolutions, numbers: [Int])],
        into network: @autoclosure @escaping () -> ComponentNetwork,
        nodeCount: Int
    ) -> ComponentSolutions {
        let restriction = parts.reduce(SolutionRestriction.none) { joined, part in
            let numbers = Dictionary(uniqueKeysWithValues: part.numbers.enumerated().map { ($0.offset, $0.element) })
            
            return joined.adding(part.solutions.restriction.renumbered(numbers))
        }
        let limit = ResourceLimits.current[.solutions]
        let numbers = parts.map(\.numbers)
        let found = joined(parts.map { $0.solutions.found }, numbers: numbers, nodeCount: nodeCount, limit: limit)
        let stop = parts.lazy.compactMap { $0.solutions.cut?.limit }.first ?? (found == nil ? .solutions : nil)
        guard let stop else {
            return ComponentSolutions(found: found ?? [], network: network(), restriction: restriction)
        }
        
        let outer = joined(
            parts.map { $0.solutions.cut?.outer ?? $0.solutions.found },
            numbers: numbers,
            nodeCount: nodeCount,
            limit: limit
        )
        
        let network = network()
        let root = network.root.map { [$0] } ?? []
        
        return ComponentSolutions(
            found: found ?? [],
            network: network,
            restriction: restriction,
            cut: (outer: outer ?? root.flatMap(restriction.restricting), limit: stop)
        )
    }
    
    // MARK: - Private
    /// The solutions of the network without the choices `nodes` are read without, which place these alone as the
    /// network's do; `nil` where there are none such, or the search for these is cut, too.
    private func searchedWhole(reading nodes: [Int]) -> ComponentSolutions? {
        let unneeded = elimination.value?.unneeded(reading: Set(nodes + restriction.nodes)) ?? []
        guard !unneeded.isEmpty else { return nil }
        
        let searched = searches.solutions(without: unneeded) { network.leavingOut(unneeded).solutions() }
        guard searched.cut == nil else { return nil }
        
        return restricted.solutions(without: unneeded) { searched.holding(restriction) }
    }
    
    /// Each way of taking one network of each list, joined into one of `nodeCount` nodes; `nil` where they number more
    /// than `limit` and than every list, as the ways of a list joined with single networks are no more than it holds.
    private static func joined(
        _ lists: [[SettledNetwork]],
        numbers: [[Int]],
        nodeCount: Int,
        limit: Int
    ) -> [SettledNetwork]? {
        var count = 1
        for list in lists {
            let product = count.multipliedReportingOverflow(by: list.count)
            guard
                !product.overflow,
                count == 1 || list.count == 1 || product.partialValue <= limit
            else {
                return nil
            }
            
            count = product.partialValue
        }
        
        var ways: [[SettledNetwork]] = [[]]
        for list in lists {
            ways = ways.flatMap { way in list.map { way + [$0] } }
        }
        
        return ways.map { way in
            SettledNetwork(count: nodeCount, joining: Array(zip(way, numbers)))
        }
    }
    
    /// How far `to` lies after `from` over the networks' placements together; `nil` where there are none. A network
    /// whose bounds the range so far holds widens it no further. The links each is read without are found once, by its
    /// number, from `first` on.
    private func distance(
        from: Int,
        to: Int,
        over networks: [SettledNetwork],
        numberedFrom first: Int
    ) -> DistanceRange? {
        var range: DistanceRange?
        for (index, network) in networks.enumerated() {
            if let range, range.joined(with: network.matrix.distance(from: from, to: to)) == range {
                continue
            }
            
            let elimination = eliminations.elimination(of: network, numbered: first + index)
            let distance = network.distance(from: from, to: to, by: elimination)
            range = range?.joined(with: distance) ?? distance
        }
        
        return range
    }
}
