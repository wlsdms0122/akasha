//
//  RelaxationBranchAndBound.swift
//  Akasha
//

/// Branch and bound over a settled network's linear relaxation, deciding whether it has a placement on the granule
/// starts of its alignments and steps. A model off them is cut off by splitting the network into branches, each one
/// settled with differences, which every placement on the starts meets one of; branches are visited depth first, and
/// each settled counts against `relaxation_branches`.
struct RelaxationBranchAndBound {
    // MARK: - Property
    /// The alignments and steps a placement on the starts meets.
    private let atoms: [TimeAtom]
    /// The nodes those atoms read, which the relaxation reads besides those of the links.
    private let nodes: [Int]
    
    // MARK: - Initializer
    /// Branch and bound on the starts of `atoms`, the alignments and steps of the network it decides.
    init(atoms: [TimeAtom]) {
        self.atoms = atoms
        self.nodes = Array(Set(atoms.flatMap(\.nodes))).sorted()
    }
    
    // MARK: - Public
    /// `found` where a branch's model lies on the starts and meets every step, with the differences that hold each as
    /// it does (`TimeAtom.held(at:)`); `empty` where every branch is left with no such model; `stopped` where the
    /// branches pass `relaxation_branches`. The network is left as it was; changes must be recorded.
    func decide(_ network: inout SettledNetwork) -> (outcome: SearchOutcome, held: [TimeAtom]) {
        let start = network.mark
        defer { network.undo(to: start) }
        
        let limits = ResourceLimits.current
        var branchCount = 0
        // The branches of each split left to settle, the next last, with the mark each is settled from.
        var frames: [(branches: [[TimeAtom]], mark: SettledNetwork.SettledMark)] = []
        var isVisiting = true
        while true {
            if isVisiting {
                isVisiting = false
                guard let branches = split(network) else { return (outcome: .found, held: held(in: network)) }
                
                frames.append((branches: branches.reversed(), mark: network.mark))
            }
            guard var frame = frames.popLast() else { return (outcome: .empty, held: []) }
            
            network.undo(to: frame.mark)
            guard let branch = frame.branches.popLast() else { continue }
            
            frames.append(frame)
            branchCount += 1
            guard limits.allows(branchCount, within: .relaxationBranches) else { return (outcome: .stopped, held: []) }
            
            isVisiting = network.settle(branch)
        }
    }
    
    // MARK: - Private
    /// The differences that hold each atom as the relaxation's model, which meets every one, does.
    private func held(in network: SettledNetwork) -> [TimeAtom] {
        var relaxation = LinearRelaxation(of: network, reading: nodes)
        guard let model = relaxation.model() else { return [] }
        
        return atoms.flatMap { atom in atom.held { Self.instant(of: $1, from: $0, in: model) } }
    }
    
    /// The branches that cut off the relaxation's model where it lies off the starts of an alignment, or of a step's
    /// source, or puts a step's `to` off the image of its `from`; none where the relaxation has no model, and `nil`
    /// where the model meets every alignment and step.
    private func split(_ network: SettledNetwork) -> [[TimeAtom]]? {
        var relaxation = LinearRelaxation(of: network, reading: nodes)
        guard let model = relaxation.model() else { return [] }
        
        for atom in atoms {
            switch atom {
            case let .alignment(node, origin, granularity):
                if let branches = Self.split(node, from: origin, onto: granularity, in: model) {
                    return branches
                }
                
            case let .step(from, to, origin, step):
                if let branches = Self.split(from, from: origin, onto: step.source, in: model) {
                    return branches
                }
                
                let start = Self.instant(of: from, from: origin, in: model)
                let image = step.apply(start)
                guard image.map({ Rational($0) }) != Self.offset(of: to, from: origin, in: model) else { continue }
                
                return Self.split(from, to, from: origin, at: start, in: step.source, image: image)
                
            case .difference, .link, .never, .unknown:
                continue
            }
        }
        
        return nil
    }
    
    /// Where `node` lies off the starts of `granularity` from `origin` in the model, between the latest start `s`
    /// below and the earliest `n` above: the branches `node - origin <= s` and `node - origin >= n`, each where that
    /// start is admitted. `nil` where it lies on a start.
    private static func split(
        _ node: Int,
        from origin: Int,
        onto granularity: Granularity,
        in model: [Int: Rational]
    ) -> [[TimeAtom]]? {
        let value = offset(of: node, from: origin, in: model)
        let floor = value.floor
        if value.isInteger, granularity.ceil(floor) == floor {
            return nil
        }
        
        var branches: [[TimeAtom]] = []
        if let below = granularity.floor(floor) {
            branches.append([.difference(from: origin, to: node, most: Bound(below))])
        }
        if let above = granularity.ceil(value.ceiling) {
            branches.append([.difference(from: node, to: origin, most: Bound(-above))])
        }
        
        return branches
    }
    
    /// Where `from` lies on the start `start` of `source` but the step's `to` off its image `image`: the branches
    /// `from - origin <= previous(start)`, `from - origin = start` with `to - origin = image`, and
    /// `from - origin >= next(start)`, each where that start is admitted, and the second where `image` is. Each cuts
    /// the model off by itself, whatever settling carries through the step.
    private static func split(
        _ from: Int,
        _ to: Int,
        from origin: Int,
        at start: BigInteger,
        in source: Granularity,
        image: BigInteger?
    ) -> [[TimeAtom]] {
        var branches: [[TimeAtom]] = []
        if let previous = source.previous(start) {
            branches.append([.difference(from: origin, to: from, most: Bound(previous))])
        }
        if let image {
            branches.append([
                .difference(from: origin, to: from, most: Bound(start)),
                .difference(from: from, to: origin, most: Bound(-start)),
                .difference(from: origin, to: to, most: Bound(image)),
                .difference(from: to, to: origin, most: Bound(-image))
            ])
        }
        if let next = source.next(start) {
            branches.append([.difference(from: from, to: origin, most: Bound(-next))])
        }
        
        return branches
    }
    
    /// How far `node` lies after `origin` in the model.
    private static func offset(of node: Int, from origin: Int, in model: [Int: Rational]) -> Rational {
        (model[node] ?? .zero) - (model[origin] ?? .zero)
    }
    
    /// How far `node` lies after `origin` in the model, a whole instant.
    private static func instant(of node: Int, from origin: Int, in model: [Int: Rational]) -> BigInteger {
        offset(of: node, from: origin, in: model).floor
    }
}
