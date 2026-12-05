//
//  Placement.swift
//  Akasha
//

/// One placement of every node of a network: node `n` lies `values[n] / scale` granules after node 0. It is built
/// within a settled network's bounds, which every placement meets but which alignments, steps and links may leave
/// looser than their placements, so it proves a history only where it meets every atom.
///
/// Instants are real, and a strict bound has no last instant within it, so each bound is read in steps of one
/// `scale`th of a granule, a strict one a step short. A cycle of bounds some real placement meets has a sum above zero
/// or no strict bound, and a simple cycle has no more strict bounds than nodes, so with `scale` above the number of
/// nodes it is met still. Each node then lies as early as the bounds so read let it, which meets every bound at once.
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
    /// leaves a node no earliest start. A node that may lie ever earlier is first held no earlier than the least the
    /// nodes bounded below let it, less one, so that holding it there bounds no node bounded below more tightly. Where
    /// the network rounds bounds, the held bounds are settled onto it, as rounding may move the nodes they hold. With
    /// `isWhole`, each bound is read in whole granules, a strict one a granule short, so every node lies on a whole
    /// instant; a cycle of strict bounds that real placements meet may then be missed.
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
    
    // MARK: - Public
    /// How many instants the node lies after node 0; `nil` where it lies between two.
    func instant(of node: Int) -> Int? {
        instant(from: 0, to: node)
    }
    
    /// Whether every atom holds.
    func meets(_ atoms: [TimeAtom]) -> Bool {
        atoms.allSatisfy(meets)
    }
    
    /// Whether some alternative holds.
    func meets(_ constraint: TimeConstraint) -> Bool {
        constraint.alternatives.contains { meets($0) }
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
