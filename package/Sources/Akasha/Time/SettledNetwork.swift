//
//  SettledNetwork.swift
//  Akasha
//

/// A network settled under a set of atoms: the bounds its differences leave, and the alignments, steps and links it
/// holds, each of which tightens the bounds again, with every lattice of starts, until nothing changes. Each rounds a
/// node's bounds from its calendar's start to the starts it may lie on, carries bounds from one granule's start to the
/// other's both ways, keeps two nodes on one lattice a whole number of its steps apart, or bounds each of a link's
/// distances by the other's. More atoms can be settled onto it, in place or onto a copy, and nodes no atom reads yet
/// added to it; changes made in place can be recorded and undone.
struct SettledNetwork {
    // MARK: - Property
    /// Rounds of tightening before the network is taken as settled, and starts a step's bound is carried over.
    private static let roundLimit = 2_000
    private static let searchLimit = 4_096
    
    private(set) var matrix: DistanceMatrix
    /// The alignments, steps and links settled so far.
    private var rounded: [TimeAtom]
    /// The nodes aligned to each lattice of starts, by `[origin, step, phase]`.
    private var lattices: [[Int]: [Int]]
    
    /// Whether it holds differences alone, so that tightening a bound rounds no other.
    var holdsDifferencesAlone: Bool {
        rounded.isEmpty
    }
    
    /// The point `undo(to:)` returns to.
    var mark: (matrix: (changed: Int, isExact: Bool), rounded: [TimeAtom], lattices: [[Int]: [Int]]) {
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
                    lattices[[origin, lattice.step, lattice.phase], default: []].append(node)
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
        
        for _ in 0..<SettledNetwork.roundLimit {
            var isTightened = false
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
            for (key, nodes) in lattices {
                switch SettledNetwork.tighten(&matrix, nodes: nodes, onStepsOf: key[1]) {
                case .emptied:
                    return false
                    
                case .tightened:
                    isTightened = true
                    
                case .unchanged:
                    break
                }
            }
            guard isTightened else { break }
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
        to mark: (matrix: (changed: Int, isExact: Bool), rounded: [TimeAtom], lattices: [[Int]: [Int]])
    ) {
        matrix.undo(to: mark.matrix)
        rounded = mark.rounded
        lattices = mark.lattices
    }
    
    /// The network with `count` nodes more, which no atom reads.
    func grown(by count: Int) -> SettledNetwork {
        var network = self
        network.matrix = matrix.grown(by: count)
        
        return network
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
        var result = Tightening.unchanged
        if
            let least = earliest(of: from, from: origin, in: matrix),
            let start = try? source.ceil(least.value, isStrict: least.isStrict),
            let first = try? step.apply(start)
        {
            result = combine(result, raise(&matrix, node: to, origin: origin, to: first))
            if let bound = earliest(of: to, from: origin, in: matrix) {
                var candidate: Int? = start
                for _ in 0..<SettledNetwork.searchLimit {
                    guard
                        let current = candidate,
                        let image = try? step.apply(current),
                        image < bound.value || bound.isStrict && image == bound.value
                    else {
                        break
                    }
                    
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
                for _ in 0..<SettledNetwork.searchLimit {
                    guard
                        let current = candidate,
                        let image = try? step.apply(current),
                        image > bound.value || bound.isStrict && image == bound.value
                    else {
                        break
                    }
                    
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
    
    /// Two nodes on one lattice lie a multiple of its step apart.
    private static func tighten(_ matrix: inout DistanceMatrix, nodes: [Int], onStepsOf step: Int) -> Tightening {
        let lattice = Lattice(step: step, phase: 0)
        var result = Tightening.unchanged
        for first in nodes {
            for second in nodes where first != second {
                guard
                    let most = matrix.most(from: first, to: second),
                    let rounded = try? lattice.rounded(most)
                else {
                    continue
                }
                
                result = combine(result, matrix.tighten(from: first, to: second, rounded))
            }
        }
        
        return result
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
