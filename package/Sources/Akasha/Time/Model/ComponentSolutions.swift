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
    let found: [SettledNetwork]
    /// The network searched.
    let network: ComponentNetwork
    /// The restriction each of the network's solutions is given.
    let restriction: SolutionRestriction
    /// Where the search stopped before visiting every choice: networks each solution lies within, and the limit the
    /// search stopped at.
    let cut: (outer: [SettledNetwork], limit: ResourceLimit)?
    
    private let cache = DistanceCache()
    
    /// Whether no solution is held: none found where every one is, or none within the outer networks.
    var isEmpty: Bool {
        (cut?.outer ?? found).isEmpty
    }
    
    /// Networks whose distances together hold every solution's: the solutions where every one is found, or else the
    /// outer networks, the limit the search stopped at recorded.
    var bounding: [SettledNetwork] {
        guard let cut else { return found }
        
        ResourceLimits.current.record([cut.limit])
        
        return cut.outer
    }
    
    // MARK: - Initializer
    init(
        found: [SettledNetwork],
        network: ComponentNetwork,
        restriction: SolutionRestriction = .none,
        cut: (outer: [SettledNetwork], limit: ResourceLimit)? = nil
    ) {
        self.found = found
        self.network = network
        self.restriction = restriction
        self.cut = cut
    }
    
    // MARK: - Public
    /// How far the node `to` lies after the node `from` over every solution; `nil` where none is held. Where the found
    /// ones do not bound it as the outer networks do and the search for the rest stops, it is the outer networks'
    /// bound as that search drew it in, and the limit it stopped at is recorded.
    func distance(from: Int, to: Int) -> DistanceRange? {
        let inner = Self.distance(from: from, to: to, over: found)
        guard let cut else { return inner }
        
        let outer = Self.distance(from: from, to: to, over: cut.outer)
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
            found: found.flatMap(restriction.restricting),
            network: network,
            restriction: self.restriction.adding(restriction),
            cut: cut.map { (outer: $0.outer.flatMap(restriction.restricting), limit: $0.limit) }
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
    
    /// The solutions of components joined into `network`, each part's nodes numbered there as `numbers` gives them by
    /// their number in the part: each solution of each part with any of every other's, under the restrictions of all.
    /// Where a part's search stopped, or the solutions number more than the `solutions` limit, they are cut, and the
    /// network without its choices holds them where their outer networks number more too.
    static func joining(
        _ parts: [(solutions: ComponentSolutions, numbers: [Int])],
        into network: ComponentNetwork
    ) -> ComponentSolutions {
        let restriction = parts.reduce(SolutionRestriction.none) { joined, part in
            let numbers = Dictionary(uniqueKeysWithValues: part.numbers.enumerated().map { ($0.offset, $0.element) })
            
            return joined.adding(part.solutions.restriction.renumbered(numbers))
        }
        let limit = ResourceLimits.current[.solutions]
        let numbers = parts.map(\.numbers)
        let found = joined(parts.map { $0.solutions.found }, numbers: numbers, network: network, limit: limit)
        let stop = parts.lazy.compactMap { $0.solutions.cut?.limit }.first ?? (found == nil ? .solutions : nil)
        guard let stop else {
            return ComponentSolutions(found: found ?? [], network: network, restriction: restriction)
        }
        
        let outer = joined(
            parts.map { $0.solutions.cut?.outer ?? $0.solutions.found },
            numbers: numbers,
            network: network,
            limit: limit
        )
        
        let root = network.root.map { [$0] } ?? []
        
        return ComponentSolutions(
            found: found ?? [],
            network: network,
            restriction: restriction,
            cut: (outer: outer ?? root.flatMap(restriction.restricting), limit: stop)
        )
    }
    
    // MARK: - Private
    /// Each way of taking one network of each list, joined into one of `network`'s nodes; `nil` where they number more
    /// than `limit`.
    private static func joined(
        _ lists: [[SettledNetwork]],
        numbers: [[Int]],
        network: ComponentNetwork,
        limit: Int
    ) -> [SettledNetwork]? {
        var count = 1
        for list in lists {
            let product = count.multipliedReportingOverflow(by: list.count)
            guard !product.overflow, product.partialValue <= limit else { return nil }
            
            count = product.partialValue
        }
        
        var ways: [[SettledNetwork]] = [[]]
        for list in lists {
            ways = ways.flatMap { way in list.map { way + [$0] } }
        }
        
        return ways.map { way in
            SettledNetwork(count: network.nodeCount, joining: Array(zip(way, numbers)))
        }
    }
    
    /// How far `to` lies after `from` over the networks' placements together; `nil` where there are none. A network
    /// whose bounds the range so far holds widens it no further.
    private static func distance(from: Int, to: Int, over networks: [SettledNetwork]) -> DistanceRange? {
        networks.reduce(nil) { range, network in
            guard let range else { return network.distance(from: from, to: to) }
            guard range.joined(with: network.matrix.distance(from: from, to: to)) != range else { return range }
            
            return range.joined(with: network.distance(from: from, to: to))
        }
    }
}
