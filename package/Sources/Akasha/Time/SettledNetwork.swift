//
//  SettledNetwork.swift
//  Akasha
//

/// A network settled under a set of atoms: the bounds its differences leave, tightened again by each alignment, step,
/// link and lattice of starts it holds until nothing changes. Changes made in place can be recorded and undone.
struct SettledNetwork {
    // MARK: - Property
    private(set) var matrix: DistanceMatrix
    /// The alignments, steps and links settled so far.
    private var rounded: [TimeAtom]
    /// The nodes aligned to each lattice of starts, by its step and then by `[origin, phase]`.
    private var lattices: [Int: [[Int]: [Int]]]
    
    /// Whether it holds differences alone, so that tightening a bound rounds no other.
    var holdsDifferencesAlone: Bool {
        rounded.isEmpty
    }
    
    /// The point `undo(to:)` returns to.
    var mark: (matrix: (changed: Int, isExact: Bool), rounded: [TimeAtom], lattices: [Int: [[Int]: [Int]]]) {
        (matrix: matrix.mark, rounded: rounded, lattices: lattices)
    }
    
    /// The same network, with no changes recorded.
    var unrecorded: SettledNetwork {
        var network = self
        network.matrix = matrix.unrecorded
        
        return network
    }
    
    // MARK: - Initializer
    /// The network of `count` nodes under no atom.
    init(count: Int) {
        self.matrix = DistanceMatrix(count: count)
        self.rounded = []
        self.lattices = [:]
    }
    
    // MARK: - Public
    /// The network with the atoms settled onto it: tightened by their differences, then by rounds of tightening by
    /// every alignment, step, link and lattice it holds until nothing changes. `nil` where no placement is left.
    func settled(_ atoms: [TimeAtom]) -> SettledNetwork? {
        var network = self
        
        return network.settle(atoms) ? network : nil
    }
    
    // Settles the atoms onto the network as `settled(_:)` does; `false` where no placement is left, with the network
    // then part settled.
    mutating func settle(_ atoms: [TimeAtom]) -> Bool {
        var isChanged = false
        for atom in atoms {
            switch atom {
            case let .difference(from, to, most):
                switch matrix.tighten(from: from, to: to, most) {
                case .emptied:
                    return false
                    
                case .tightened:
                    isChanged = true
                    
                case .unchanged:
                    break
                }
                
            case let .alignment(node, origin, granularity):
                rounded.append(atom)
                if let lattice = granularity.lattice {
                    lattices[lattice.step, default: [:]][[origin, lattice.phase], default: []].append(node)
                }
                isChanged = true
                
            case .step, .link:
                rounded.append(atom)
                isChanged = true
                
            case .never:
                return false
                
            case .unknown:
                break
            }
        }
        // A settled network that no atom changed is settled still.
        guard isChanged else { return true }
        
        // Past `tightening_rounds` rounds the network is taken as settled, its bounds still holding in every placement.
        let limits = ResourceLimits.current
        var rounds = 0
        var isTightened = true
        while isTightened, limits.allows(rounds + 1, within: .tighteningRounds) {
            rounds += 1
            isTightened = false
            for atom in rounded {
                switch SettledNetwork.tighten(&matrix, by: atom) {
                case .emptied:
                    return false
                    
                case .tightened:
                    isTightened = true
                    
                case .unchanged:
                    break
                }
            }
            for (step, nodes) in lattices {
                switch SettledNetwork.tighten(&matrix, nodes: nodes, onStepsOf: step) {
                case .emptied:
                    return false
                    
                case .tightened:
                    isTightened = true
                    
                case .unchanged:
                    break
                }
            }
        }
        
        return true
    }
    
    /// The network with each node a link reads held, one after another, at the earliest whole instant left to it, or
    /// the latest where none is earliest; `nil` where holding one leaves no placement. Settling carries each onto the
    /// distances it is linked to, so a placement built within the bounds then meets the links where one built before
    /// need not.
    func pinningLinkedNodes() -> SettledNetwork? {
        var network = self
        var held: Set<Int> = [0]
        for atom in rounded {
            guard case let .link(link) = atom else { continue }
            
            for node in [link.from, link.to, link.baseFrom, link.baseTo] where held.insert(node).inserted {
                let range = network.matrix.distance(from: 0, to: node)
                let instant: Int?
                if let least = range.least {
                    instant = least.isStrict ? try? least.value.adding(1) : least.value
                } else if let most = range.most {
                    instant = most.isStrict ? try? most.value.subtracting(1) : most.value
                } else {
                    instant = 0
                }
                guard
                    let instant,
                    let back = try? instant.negated(),
                    let pinned = network.settled([
                        .difference(from: 0, to: node, most: Bound(instant)),
                        .difference(from: node, to: 0, most: Bound(back))
                    ])
                else {
                    return nil
                }
                
                network = pinned
            }
        }
        
        return network
    }
    
    // Records each change from here on, so that `undo(to:)` can take it back.
    mutating func record() {
        matrix.record()
    }
    
    // Takes back every change made since `mark`.
    mutating func undo(
        to mark: (matrix: (changed: Int, isExact: Bool), rounded: [TimeAtom], lattices: [Int: [[Int]: [Int]]])
    ) {
        matrix.undo(to: mark.matrix)
        rounded = mark.rounded
        lattices = mark.lattices
    }
    
    /// The network with the bounds `matrix` holds, settled under the same atoms.
    func holding(_ matrix: DistanceMatrix) -> SettledNetwork {
        var network = self
        network.matrix = matrix
        
        return network
    }
    
    /// The network with `count` nodes more, which no atom reads.
    func grown(by count: Int) -> SettledNetwork {
        var network = self
        network.matrix = matrix.grown(by: count)
        
        return network
    }
    
    /// The network with `count` nodes more, which no atom reads, its bounds in storage no other network shares.
    func owned(growingBy count: Int) -> SettledNetwork {
        var network = self
        network.matrix = matrix.owned(growingBy: count)
        
        return network
    }
    
    // Gives up the storage of the bounds for the next owned network to fill, leaving the network with none.
    mutating func release() {
        matrix.release()
    }
    
    // MARK: - Private
    private static func tighten(_ matrix: inout DistanceMatrix, by atom: TimeAtom) -> Tightening {
        switch atom {
        case let .alignment(node, origin, granularity):
            return align(&matrix, node: node, origin: origin, to: granularity)
            
        case let .step(from, to, origin, step):
            return carry(&matrix, from: from, to: to, origin: origin, through: step)
            
        case let .link(link):
            return [link, link.crossed, link.reversed, link.crossed.reversed].reduce(.unchanged) { result, link in
                combine(result, narrow(&matrix, by: link))
            }
            
        case .difference, .never, .unknown:
            return .unchanged
        }
    }
    
    /// Rounds the node's bounds from `origin` to the starts it may lie on.
    private static func align(
        _ matrix: inout DistanceMatrix,
        node: Int,
        origin: Int,
        to granularity: Granularity
    ) -> Tightening {
        var result = Tightening.unchanged
        // A bound past `Int`'s range is left as it is.
        do {
            if let least = earliest(of: node, from: origin, in: matrix) {
                guard let start = try granularity.ceil(least.value, isStrict: least.isStrict) else { return .emptied }
                
                result = combine(result, raise(&matrix, node: node, origin: origin, to: start))
            }
            if let most = matrix.most(from: origin, to: node) {
                guard let start = try granularity.floor(most.value, isStrict: most.isStrict) else { return .emptied }
                
                result = combine(result, matrix.tighten(from: origin, to: node, Bound(start)))
            }
        } catch {
            return result
        }
        
        return result
    }
    
    /// Carries bounds through the step: `to` lies between the images of `from`'s bounds, and `from` between the
    /// first and the last start whose image lies within `to`'s.
    private static func carry(
        _ matrix: inout DistanceMatrix,
        from: Int,
        to: Int,
        origin: Int,
        through step: GranuleStep
    ) -> Tightening {
        let source = step.source
        // Past `granule_steps` starts the bound is carried to the last start reached, which every placement keeps.
        let limits = ResourceLimits.current
        var result = Tightening.unchanged
        if
            let least = earliest(of: from, from: origin, in: matrix),
            let start = try? source.ceil(least.value, isStrict: least.isStrict),
            let first = try? step.apply(start)
        {
            result = combine(result, raise(&matrix, node: to, origin: origin, to: first))
            if let bound = earliest(of: to, from: origin, in: matrix) {
                var candidate: Int? = start
                var steps = 0
                while
                    let current = candidate,
                    let image = try? step.apply(current),
                    image < bound.value || bound.isStrict && image == bound.value,
                    limits.allows(steps + 1, within: .granuleSteps)
                {
                    steps += 1
                    candidate = try? source.next(current)
                }
                if let candidate {
                    result = combine(result, raise(&matrix, node: from, origin: origin, to: candidate))
                }
            }
        }
        if
            let most = matrix.most(from: origin, to: from),
            let start = try? source.floor(most.value, isStrict: most.isStrict),
            let last = try? step.apply(start)
        {
            result = combine(result, matrix.tighten(from: origin, to: to, Bound(last)))
            if let bound = matrix.most(from: origin, to: to) {
                var candidate: Int? = start
                var steps = 0
                while
                    let current = candidate,
                    let image = try? step.apply(current),
                    image > bound.value || bound.isStrict && image == bound.value,
                    limits.allows(steps + 1, within: .granuleSteps)
                {
                    steps += 1
                    candidate = try? source.previous(current)
                }
                if let candidate {
                    result = combine(result, matrix.tighten(from: origin, to: from, Bound(candidate)))
                }
            }
        }
        
        return result
    }
    
    /// Bounds the link's first distance by the base distance's bounds moved by its range.
    private static func narrow(_ matrix: inout DistanceMatrix, by link: DifferenceLink) -> Tightening {
        link.narrowings(in: matrix).reduce(.unchanged) { result, narrowing in
            combine(result, matrix.tighten(from: narrowing.from, to: narrowing.to, narrowing.most))
        }
    }
    
    /// Two nodes on lattices of one step, by `[origin, phase]`, lie their phases' difference apart and a multiple of
    /// the step more where their origins lie a fixed distance apart, as one origin does from itself; where the
    /// distance between the origins varies, so does that between the nodes, and it is left to the alignments.
    private static func tighten(
        _ matrix: inout DistanceMatrix,
        nodes lattices: [[Int]: [Int]],
        onStepsOf step: Int
    ) -> Tightening {
        var result = Tightening.unchanged
        for (key, nodes) in lattices {
            for (otherKey, others) in lattices {
                guard let lattice = difference(from: key, to: otherKey, onStepsOf: step, in: matrix) else { continue }
                
                for first in nodes {
                    for second in others where first != second {
                        guard
                            let most = matrix.most(from: first, to: second),
                            let rounded = try? lattice.rounded(most)
                        else {
                            continue
                        }
                        
                        result = combine(result, matrix.tighten(from: first, to: second, rounded))
                    }
                }
            }
        }
        
        return result
    }
    
    /// The distances a node of the lattice `second` may lie after one of `first`, each by `[origin, phase]`: the
    /// origins' fixed distance plus the phases' difference, and a multiple of `step`; `nil` where the origins lie no
    /// fixed distance apart.
    private static func difference(
        from first: [Int],
        to second: [Int],
        onStepsOf step: Int,
        in matrix: DistanceMatrix
    ) -> Lattice? {
        var distance = 0
        if first[0] != second[0] {
            let range = matrix.distance(from: first[0], to: second[0])
            guard let least = range.least, let most = range.most, least == most, !most.isStrict else { return nil }
            
            distance = most.value
        }
        // Each phase lies below the step, so neither sum leaves `Int`'s range.
        let phase = distance - distance.flooredDivision(by: step) * step + second[1] - first[1]
        
        return Lattice(step: step, phase: phase)
    }
    
    /// The least `node` lies after `origin`.
    private static func earliest(of node: Int, from origin: Int, in matrix: DistanceMatrix) -> Bound? {
        matrix.distance(from: origin, to: node).least
    }
    
    private static func raise(_ matrix: inout DistanceMatrix, node: Int, origin: Int, to least: Int) -> Tightening {
        guard least != Int.min else { return .unchanged }
        
        return matrix.tighten(from: node, to: origin, Bound(-least))
    }
    
    private static func combine(_ first: Tightening, _ second: Tightening) -> Tightening {
        if first == .emptied || second == .emptied {
            return .emptied
        }
        
        return first == .tightened || second == .tightened ? .tightened : .unchanged
    }
}
