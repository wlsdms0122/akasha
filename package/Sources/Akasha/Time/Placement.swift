//
//  Placement.swift
//  Akasha
//

/// One placement of every node of a network: node `n` lies `values[n] / scale` granules after node 0, as early as the
/// network's bounds let it. Alignments, steps and links may leave those bounds looser than their placements, so it
/// proves a history only where it meets every atom. A strict bound is read a `1 / scale` granule short; with `scale`
/// above the number of nodes, every cycle of bounds some real placement meets is met still.
struct Placement {
    // MARK: - Property
    private let scale: Int
    private let values: [Int]
    
    /// Whether every node lies on a whole instant.
    var isWhole: Bool {
        values.allSatisfy { $0 % scale == 0 }
    }
    
    // MARK: - Initializer
/// The earliest placement within the network's bounds; `nil` where a number leaves `Int`'s range or the network
/// leaves a node no earliest start. A node that may lie ever earlier is first held no earlier than one before the
/// least the nodes bounded below let it, which bounds none of them more tightly, and the hold is settled onto a network
/// that rounds, as rounding may move it. With `isWhole`, bounds are read in whole granules, and a cycle of strict
/// bounds that real placements meet may then be missed.
    init?(within network: SettledNetwork, isWhole: Bool = false) {
        let count = network.matrix.count
        let starts = (0..<count).map { network.matrix.most(from: $0, to: 0) }
        var held: [Int: Bound] = [:]
        for node in 1..<max(count, 1) where starts[node] == nil {
            guard
                let earliest = Placement.earliest(of: node, in: network.matrix, starts: starts),
                let most = try? earliest.negated()
            else {
                return nil
            }
            
            held[node] = Bound(most)
        }
        var matrix = network.matrix
        if !network.holdsDifferencesAlone, !held.isEmpty {
            let atoms = held.map { TimeAtom.difference(from: $0.key, to: 0, most: $0.value) }
            guard let bounded = network.settled(atoms) else { return nil }
            
            matrix = bounded.matrix
            held = [:]
        }
        
        let scale = isWhole ? 1 : count + 1
        var distances: [Int] = []
        // Paths of more bounds may count more strict ones, so the shortest path to node 0 is found over every path. A
        // path from a node bounded below that is longer than its direct bound is a whole granule longer, more steps
        // than it has strict bounds, so only bounds on paths as short as the direct one are followed from it.
        var edges: [[(next: Int, weight: Int)]] = []
        let backs = (0..<count).map { matrix.most(from: $0, to: 0) }
        for node in 0..<count {
            let heldBound = held[node]
            guard
                let direct = heldBound ?? backs[node],
                let weight = Placement.weight(of: direct, scale: scale)
            else {
                return nil
            }
            
            var followed: [(next: Int, weight: Int)] = []
            for next in 1..<max(count, 1) where next != node {
                guard let bound = matrix.most(from: node, to: next) else { continue }
                
                if heldBound == nil {
                    guard
                        let back = backs[next],
                        bound.value.addingReportingOverflow(back.value) == (direct.value, false)
                    else {
                        continue
                    }
                }
                guard let weight = Placement.weight(of: bound, scale: scale) else { return nil }
                
                followed.append((next: next, weight: weight))
            }
            distances.append(weight)
            edges.append(followed)
        }
        for _ in 0..<count {
            var isChanged = false
            for node in 0..<count {
                for edge in edges[node] {
                    guard let path = try? edge.weight.adding(distances[edge.next]) else { return nil }
                    
                    if path < distances[node] {
                        distances[node] = path
                        isChanged = true
                    }
                }
            }
            guard isChanged else { break }
        }
        guard distances.first == 0, let values = try? distances.map({ try $0.negated() }) else { return nil }
        
        self.scale = scale
        self.values = values
    }
    
    /// The placements of networks that share node 0 alone, joined into one of `count` nodes: each part's node at its
    /// number there, the node `nodes` gives, lies where the part's placement puts it, and a node in no part at node 0.
    /// `nil` where a number leaves `Int`'s range.
    init?(count: Int, joining parts: [(placement: Placement, nodes: [Int])]) {
        var scale = 1
        for part in parts {
            let product = (scale / Placement.divisor(scale, part.placement.scale))
                .multipliedReportingOverflow(by: part.placement.scale)
            guard !product.overflow else { return nil }
            
            scale = product.partialValue
        }
        
        var values = [Int](repeating: 0, count: count)
        for part in parts {
            let factor = scale / part.placement.scale
            for (number, node) in part.nodes.enumerated() {
                guard let value = try? part.placement.values[number].multiplied(by: factor) else { return nil }
                
                values[node] = value
            }
        }
        
        self.scale = scale
        self.values = values
    }
    
    // MARK: - Public
    /// How many instants the node lies after node 0; `nil` where it lies between two.
    func instant(of node: Int) -> Int? {
        instant(from: 0, to: node)
    }
    
    /// Whether every atom holds.
    func meets(_ atoms: [TimeAtom]) -> Bool {
        atoms.allSatisfy(meets)
    }
    
    /// Whether the constraint holds.
    func meets(_ constraint: TimeConstraint) -> Bool {
        meets(constraint.formula)
    }
    
    /// Whether the formula holds: every child of a conjunction and some child of a disjunction.
    func meets(_ formula: TimeFormula) -> Bool {
        switch formula {
        case let .atom(atom):
            return meets(atom)
            
        case let .conjunction(children):
            return children.allSatisfy { meets($0) }
            
        case let .disjunction(children):
            return children.contains { meets($0) }
        }
    }
    
    func meets(_ atom: TimeAtom) -> Bool {
        switch atom {
        case let .difference(from, to, most):
            return isWithin(distance(from: from, to: to), most: most)
            
        case let .alignment(node, origin, granularity):
            guard let instant = instant(from: origin, to: node) else { return false }
            
            return (try? granularity.ceil(instant)) == instant
            
        case let .step(from, to, origin, step):
            guard let start = instant(from: origin, to: from), let image = instant(from: origin, to: to) else {
                return false
            }
            
            return (try? step.source.ceil(start)) == start && (try? step.apply(start)) == image
            
        case let .link(link):
            guard
                let first = distance(from: link.from, to: link.to),
                let base = distance(from: link.baseFrom, to: link.baseTo),
                let difference = try? first.subtracting(base)
            else {
                return false
            }
            
            return isWithin(difference, least: link.range.least) && isWithin(difference, most: link.range.most)
            
        case .never, .unknown:
            return false
        }
    }
    
    // MARK: - Private
    /// The greatest common divisor of two positive numbers.
    private static func divisor(_ first: Int, _ second: Int) -> Int {
        second == 0 ? first : divisor(second, first % second)
    }
    
    /// The instant a node bounded below by no other is held no earlier than: one less than the least each node bounded
    /// below, node 0 among them, lets it lie, or 0 where none bounds it above. `starts` holds the most node 0 lies
    /// after each node.
    private static func earliest(of node: Int, in matrix: DistanceMatrix, starts: [Bound?]) -> Int? {
        var least: Int?
        for other in 0..<matrix.count where other != node {
            guard let back = starts[other], let most = matrix.most(from: other, to: node) else { continue }
            guard let value = try? most.value.subtracting(back.value).subtracting(1) else { return nil }
            
            least = least.map { min($0, value) } ?? value
        }
        
        return least ?? 0
    }
    
    /// A bound in steps of one `scale`th of a granule, a strict one a step short.
    private static func weight(of bound: Bound, scale: Int) -> Int? {
        guard let value = try? bound.value.multiplied(by: scale) else { return nil }
        
        return bound.isStrict ? try? value.subtracting(1) : value
    }
    
    /// How far `to` lies after `from`, in steps.
    private func distance(from: Int, to: Int) -> Int? {
        try? values[to].subtracting(values[from])
    }
    
    /// How far `to` lies after `from`, in granules; `nil` where it is not a whole number of them.
    private func instant(from: Int, to: Int) -> Int? {
        guard let distance = distance(from: from, to: to), distance % scale == 0 else { return nil }
        
        return distance / scale
    }
    
    private func isWithin(_ distance: Int?, most: Bound?) -> Bool {
        guard let most else { return true }
        guard let distance, let limit = try? most.value.multiplied(by: scale) else { return false }
        
        return most.isStrict ? distance < limit : distance <= limit
    }
    
    private func isWithin(_ distance: Int?, least: Bound?) -> Bool {
        guard let least else { return true }
        guard let distance, let limit = try? least.value.multiplied(by: scale) else { return false }
        
        return least.isStrict ? distance > limit : distance >= limit
    }
}
