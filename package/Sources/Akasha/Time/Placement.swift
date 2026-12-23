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
    private let scale: BigInteger
    private let values: [BigInteger]
    
    /// Whether every node lies on a whole instant.
    var isWhole: Bool {
        values.allSatisfy { ($0 % scale).isZero }
    }
    
    // MARK: - Initializer
    /// The earliest placement within the network's bounds; `nil` where the network leaves a node no earliest start. A
    /// node that may lie ever earlier is first held no earlier than one before the least the nodes bounded below let
    /// it, which bounds none of them more tightly, and the hold is settled onto a network that rounds, as rounding may
    /// move it. With `isWhole`, bounds are read in whole granules, and a cycle of strict bounds that real placements
    /// meet may then be missed.
    init?(within network: SettledNetwork, isWhole: Bool = false) {
        let count = network.matrix.count
        let starts = (0..<count).map { network.matrix.most(from: $0, to: 0) }
        var held: [Int: Bound] = [:]
        for node in 1..<max(count, 1) where starts[node] == nil {
            held[node] = Bound(-Placement.earliest(of: node, in: network.matrix, starts: starts))
        }
        var matrix = network.matrix
        if !network.holdsDifferencesAlone, !held.isEmpty {
            let atoms = held.map { TimeAtom.difference(from: $0.key, to: 0, most: $0.value) }
            guard let bounded = network.settled(atoms) else { return nil }
            
            matrix = bounded.matrix
            held = [:]
        }
        
        let scale = BigInteger(isWhole ? 1 : count + 1)
        var distances: [BigInteger] = []
        // Paths of more bounds may count more strict ones, so the shortest path to node 0 is found over every path. A
        // path from a node bounded below that is longer than its direct bound is a whole granule longer, more steps
        // than it has strict bounds, so only bounds on paths as short as the direct one are followed from it.
        var edges: [[(next: Int, weight: BigInteger)]] = []
        let backs = (0..<count).map { matrix.most(from: $0, to: 0) }
        for node in 0..<count {
            let heldBound = held[node]
            guard let direct = heldBound ?? backs[node] else { return nil }
            
            var followed: [(next: Int, weight: BigInteger)] = []
            for next in 1..<max(count, 1) where next != node {
                guard let bound = matrix.most(from: node, to: next) else { continue }
                
                if heldBound == nil {
                    guard let back = backs[next], bound.value + back.value == direct.value else { continue }
                }
                followed.append((next: next, weight: Placement.weight(of: bound, scale: scale)))
            }
            distances.append(Placement.weight(of: direct, scale: scale))
            edges.append(followed)
        }
        for _ in 0..<count {
            var isChanged = false
            for node in 0..<count {
                for edge in edges[node] {
                    let path = edge.weight + distances[edge.next]
                    if path < distances[node] {
                        distances[node] = path
                        isChanged = true
                    }
                }
            }
            guard isChanged else { break }
        }
        guard distances.first == 0 else { return nil }
        
        self.scale = scale
        self.values = distances.map { -$0 }
    }
    
    /// The placements of networks that share node 0 alone, joined into one of `count` nodes: each part's node at its
    /// number there, the node `nodes` gives, lies where the part's placement puts it, and a node in no part at node 0.
    init(count: Int, joining parts: [(placement: Placement, nodes: [Int])]) {
        var scale: BigInteger = 1
        for part in parts {
            scale = scale / BigInteger.gcd(scale, part.placement.scale) * part.placement.scale
        }
        
        var values = [BigInteger](repeating: 0, count: count)
        for part in parts {
            let factor = scale / part.placement.scale
            for (number, node) in part.nodes.enumerated() {
                values[node] = part.placement.values[number] * factor
            }
        }
        
        self.scale = scale
        self.values = values
    }
    
    private init(scale: BigInteger, values: [BigInteger]) {
        self.scale = scale
        self.values = values
    }
    
    // MARK: - Public
    /// How many instants the node lies after node 0; `nil` where it lies between two.
    func instant(of node: Int) -> BigInteger? {
        instant(from: 0, to: node)
    }
    
    /// The placement with each of `components` moved by a multiple of `period` to meet the bounds of `matrix` between
    /// them: those after node 0's no earlier than those from it on let them, in order, then those before it no later
    /// than all after them do.
    func moved(_ components: StrongComponents, by period: BigInteger, within matrix: DistanceMatrix) -> Placement {
        let step = period * scale
        let members = components.members
        var values = values
        for index in members.indices.dropFirst(components.anchor + 1) {
            var periods: BigInteger?
            for node in members[index] {
                for other in members[components.anchor..<index].joined() {
                    guard let most = matrix.most(from: node, to: other) else { continue }
                    
                    let least = values[other] - values[node] - Placement.weight(of: most, scale: scale)
                    let moves = -(-least).flooredDivision(by: step)
                    periods = periods.map { max($0, moves) } ?? moves
                }
            }
            members[index].forEach { values[$0] += (periods ?? 0) * step }
        }
        for index in members.indices.prefix(components.anchor).reversed() {
            var periods: BigInteger?
            for node in members[index] {
                for other in members[(index + 1)...].joined() {
                    guard let most = matrix.most(from: other, to: node) else { continue }
                    
                    let room = values[other] - values[node] + Placement.weight(of: most, scale: scale)
                    let moves = room.flooredDivision(by: step)
                    periods = periods.map { min($0, moves) } ?? moves
                }
            }
            members[index].forEach { values[$0] += (periods ?? 0) * step }
        }
        
        return Placement(scale: scale, values: values)
    }
    
    /// Whether every atom holds.
    func meets(_ atoms: [TimeAtom]) -> Bool {
        atoms.allSatisfy(meets)
    }
    
    /// Whether the distance between every two nodes the bounds hold lies within them.
    func meets(_ bounds: DistanceMatrix) -> Bool {
        (0..<bounds.count).allSatisfy { from in
            (0..<bounds.count).allSatisfy { to in
                isWithin(distance(from: from, to: to), most: bounds.most(from: from, to: to))
            }
        }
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
            
            return granularity.ceil(instant) == instant
            
        case let .step(from, to, origin, step):
            guard let start = instant(from: origin, to: from), let image = instant(from: origin, to: to) else {
                return false
            }
            
            return step.source.ceil(start) == start && step.apply(start) == image
            
        case let .link(link):
            let difference = distance(from: link.from, to: link.to) - distance(from: link.baseFrom, to: link.baseTo)
            
            return isWithin(difference, least: link.range.least) && isWithin(difference, most: link.range.most)
            
        case .never, .unknown:
            return false
        }
    }
    
    // MARK: - Private
    /// The instant a node bounded below by no other is held no earlier than: one less than the least each node bounded
    /// below, node 0 among them, lets it lie, or 0 where none bounds it above. `starts` holds the most node 0 lies
    /// after each node.
    private static func earliest(of node: Int, in matrix: DistanceMatrix, starts: [Bound?]) -> BigInteger {
        var least: BigInteger?
        for other in 0..<matrix.count where other != node {
            guard let back = starts[other], let most = matrix.most(from: other, to: node) else { continue }
            
            let value = most.value - back.value - 1
            least = least.map { min($0, value) } ?? value
        }
        
        return least ?? 0
    }
    
    /// A bound in steps of one `scale`th of a granule, a strict one a step short.
    private static func weight(of bound: Bound, scale: BigInteger) -> BigInteger {
        let value = bound.value * scale
        
        return bound.isStrict ? value - 1 : value
    }
    
    /// How far `to` lies after `from`, in steps.
    private func distance(from: Int, to: Int) -> BigInteger {
        values[to] - values[from]
    }
    
    /// How far `to` lies after `from`, in granules; `nil` where it is not a whole number of them.
    private func instant(from: Int, to: Int) -> BigInteger? {
        let (quotient, remainder) = distance(from: from, to: to).quotientAndRemainder(dividingBy: scale)
        guard remainder.isZero else { return nil }
        
        return quotient
    }
    
    private func isWithin(_ distance: BigInteger, most: Bound?) -> Bool {
        guard let most else { return true }
        
        let limit = most.value * scale
        
        return most.isStrict ? distance < limit : distance <= limit
    }
    
    private func isWithin(_ distance: BigInteger, least: Bound?) -> Bool {
        guard let least else { return true }
        
        let limit = least.value * scale
        
        return least.isStrict ? distance > limit : distance >= limit
    }
}
