//
//  SettledNetwork.swift
//  Akasha
//

/// A network settled under a set of atoms: the bounds its differences leave, with links held only where its linear
/// relaxation has a real placement, tightened again by each alignment, step, link and lattice of starts it holds until
/// nothing changes. Changes made in place can be recorded and undone.
struct SettledNetwork: Hashable {
    // MARK: - Property
    /// The rounds after which a network still tightening is asked whether it has a placement within one period, more
    /// than most networks take to settle.
    private static let roundsBeforeHolding = 8
    
    /// A point `undo(to:)` returns to.
    typealias SettledMark = (
        matrix: Int,
        rounded: [DerivedAtom],
        lattices: [LatticeGroup]
    )
    /// An atom settled, and the branches that settled it.
    typealias DerivedAtom = (atom: TimeAtom, levels: DecisionLevels)
    /// A node aligned to a lattice of starts, and the branches that aligned it.
    typealias LatticeNode = (node: Int, levels: DecisionLevels)
    /// The nodes aligned to lattices of one step, by the lattice.
    typealias LatticeGroup = (step: BigInteger, lattices: [(key: LatticeKey, nodes: [LatticeNode])])
    
    private(set) var matrix: DistanceMatrix
    /// The alignments, steps and links settled so far.
    private var rounded: [DerivedAtom]
    /// The nodes aligned to each lattice of starts, by its step and then by its origin and phase.
    private var lattices: [LatticeGroup]
    /// The last real placement its linear relaxation was found to have, whatever was settled or undone since.
    private(set) var realPlacement = RealPlacement(instants: [:])
    /// The linear relaxation `realPlacement` was found by, kept for the next one to start from.
    private var relaxation: LinearRelaxation?
    /// Where the atoms last settled left no placement, the branches that was derived from, those made while changes
    /// were recorded being told apart.
    private(set) var conflict = DecisionLevels.none
    
    /// Whether it holds differences alone, so that tightening a bound rounds no other.
    var holdsDifferencesAlone: Bool {
        rounded.isEmpty
    }
    
    /// The alignments, steps and links settled so far.
    var rounding: [TimeAtom] {
        rounded.map(\.atom)
    }
    
    /// The differences its bounds stand for, and its alignments, steps and links.
    var atoms: [TimeAtom] {
        matrix.differences + rounding
    }
    
    /// The nodes its alignments, steps and links read.
    var roundedNodes: Set<Int> {
        Set(rounded.flatMap(\.atom.nodes))
    }
    
    /// The links settled so far.
    var links: [DifferenceLink] {
        derivedLinks.map(\.link)
    }
    
    /// The links settled so far, each with the branches that settled it.
    var derivedLinks: [(link: DifferenceLink, levels: DecisionLevels)] {
        rounded.compactMap { atom, levels in
            guard case let .link(link) = atom else { return nil }
            
            return (link: link, levels: levels)
        }
    }
    
    /// The alignments and steps settled so far.
    var alignmentsAndSteps: [TimeAtom] {
        rounded.map(\.atom).filter { !$0.isLink }
    }
    
    /// Whether it settles differences and links alone, no alignment or step: it is then its linear relaxation, which
    /// settling leaves a real placement, and one is all it needs.
    var isLinear: Bool {
        rounded.allSatisfy(\.atom.isLink)
    }
    
    /// Whether it holds links and also alignments or steps, a mixed problem: its linear relaxation's real placements
    /// then need not lie on the starts, and it is decided on them by branch and bound (`RelaxationBranchAndBound`).
    var isMixed: Bool {
        !isLinear && rounded.contains(where: \.atom.isLink)
    }
    
    /// Whether some node its alignments, steps and links read is not bounded on both sides of node 0. Where no
    /// placement is left, rounds then find nothing to tighten or tighten without end, so whether one is left is decided
    /// with such nodes held within one period (`heldWithinPeriod(_:)`).
    var isUnanchored: Bool {
        rounded.contains { atom, _ in
            atom.nodes.contains { !matrix.isBounded(from: 0, to: $0) || !matrix.isBounded(from: $0, to: 0) }
        }
    }
    
    /// Whether an alignment or a step is counted from an origin the bounds leave more than one instant. It then bounds
    /// the difference of two nodes to starts, and is neither min-closed nor max-closed: the earliest places left need
    /// not be a placement, and none need be left though rounds find nothing to tighten.
    var holdsMovingOrigin: Bool {
        rounded.contains { atom, _ in
            switch atom {
            case let .alignment(_, origin, _), let .step(_, _, origin, _):
                return matrix.distance(from: 0, to: origin).only == nil
                
            case .difference, .link, .never, .unknown:
                return false
            }
        }
    }
    
    /// Whether its earliest places need not be a placement, so that branch and bound decides it on the starts.
    private var needsBranching: Bool {
        isMixed || holdsMovingOrigin
    }
    
    /// Whether the bounds may leave no placement on the starts though it is settled.
    var isOpen: Bool {
        needsBranching || !isLinear && isUnanchored
    }
    
    /// The point `undo(to:)` returns to.
    var mark: SettledMark {
        (matrix: matrix.mark, rounded: rounded, lattices: lattices)
    }
    
    /// The same network, with no changes recorded.
    var unrecorded: SettledNetwork {
        var network = self
        network.matrix = matrix.unrecorded
        network.relaxation = nil
        
        return network
    }
    
    // MARK: - Initializer
    /// The network of `count` nodes under no atom.
    init(count: Int) {
        self.matrix = DistanceMatrix(count: count)
        self.rounded = []
        self.lattices = []
    }
    
    /// The networks of components that share node 0 alone, joined into one of `count` nodes as
    /// `DistanceMatrix(count:joining:)` joins their bounds, each part's node at its number there the node `nodes`
    /// gives, settled under the atoms of every part.
    init(count: Int, joining parts: [(network: SettledNetwork, nodes: [Int])]) {
        self.matrix = DistanceMatrix(count: count, joining: parts.map { (matrix: $0.network.matrix, nodes: $0.nodes) })
        self.rounded = []
        self.lattices = []
        var instants: [Int: DeltaRational] = [:]
        for part in parts {
            let numbers = Dictionary(uniqueKeysWithValues: part.nodes.enumerated().map { ($0.offset, $0.element) })
            for (node, instant) in part.network.realPlacement.instants {
                instants[numbers[node] ?? node] = instant
            }
            rounded += part.network.rounded.map { (atom: $0.atom.renumbered(numbers), levels: $0.levels) }
            for (step, groups) in part.network.lattices {
                for (key, nodes) in groups {
                    let renumbered = LatticeKey(origin: numbers[key.origin] ?? key.origin, phase: key.phase)
                    let aligned = nodes.map { (node: numbers[$0.node] ?? $0.node, levels: $0.levels) }
                    align(aligned, to: renumbered, onStepsOf: step)
                }
            }
        }
        self.realPlacement = RealPlacement(instants: instants)
    }
    
    // MARK: - Public
    /// Whether both hold the same bounds and settle the same atoms, whose alignments give the lattices.
    static func == (network: SettledNetwork, other: SettledNetwork) -> Bool {
        network.matrix == other.matrix && network.rounded.map(\.atom) == other.rounded.map(\.atom)
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(matrix)
    }
    
    /// How far `to` lies after `from` over the network's placements. Without links or a moving origin, every node's
    /// least bound from node 0 is a placement, and so is its most (each atom is min-closed and max-closed); every other
    /// distance is read from the network projected onto the two nodes and those its atoms read (`DistanceProblem`), as
    /// settling it held past an end reads the bounds between those alone.
    func distance(from: Int, to: Int) -> DistanceRange {
        guard
            !rounded.isEmpty,
            from != to,
            from != 0 && to != 0 || rounded.contains(where: \.atom.isLink) || holdsMovingOrigin
        else {
            return matrix.distance(from: from, to: to)
        }
        
        let held = Set([0, from, to] + rounded.flatMap(\.atom.nodes)).sorted()
        let problem = DistanceProblem(
            network: projected(onto: held),
            from: held.firstIndex(of: from) ?? 0,
            to: held.firstIndex(of: to) ?? 0
        )
        
        return ResourceLimits.current.answer(to: problem)
    }
    
    /// How the links that distances may be read without are found (`LinkElimination`); `nil` where it holds no link.
    func linkElimination() -> LinkElimination? {
        guard rounded.contains(where: \.atom.isLink) else { return nil }
        
        return LinkElimination(of: rounding, in: matrix)
    }
    
    /// How far `to` lies after `from` over the network's placements, read without the links `elimination`, its own,
    /// leaves out for the two.
    func distance(from: Int, to: Int, by elimination: LinkElimination?) -> DistanceRange {
        read(at: [from, to], by: elimination).distance(from: from, to: to)
    }
    
    /// The network without the links `elimination`, its own, leaves out where `nodes` are read: its placements put
    /// these where this one's do.
    func read(at nodes: [Int], by elimination: LinkElimination?) -> SettledNetwork {
        let unneeded = elimination?.unneeded(reading: nodes) ?? []
        guard !unneeded.isEmpty else { return self }
        
        var network = self
        network.rounded = rounded.enumerated().filter { !unneeded.contains($0.offset) }.map(\.element)
        
        return network
    }
    
    /// How far `to` lies after `from` over the placements: the bounds between them lowered to the furthest a placement
    /// reaches, found by settling the network held past it, as granule starts leave gaps, and deciding it on the starts
    /// where it is left open (`isOpen`). With links alone, it is the optima of the linear relaxation; with links and
    /// alignments or steps, each end is drawn in from the optima.
    func reachedDistance(from: Int, to: Int) -> DistanceRange {
        let bounds = matrix.distance(from: from, to: to)
        let links = links
        var optimum: DistanceRange?
        if !links.isEmpty {
            var relaxation = LinearRelaxation(of: self, reading: [from, to], from: realPlacement)
            optimum = relaxation.distance(from: from, to: to)
        }
        if let optimum, links.count == rounded.count {
            return optimum
        }
        
        let outer = optimum.map(bounds.intersected) ?? bounds
        var network = self
        network.record()
        let most = outer.most.map { network.reached(from: from, to: to, within: $0, least: outer.least) }
        let least = outer.least.map { least in
            let reversed = network.reached(from: to, to: from, within: least.negated, least: most.map(\.negated))
            
            return reversed.negated
        }
        
        return DistanceRange(least: least, most: most)
    }
    
    /// Whether it rounds by the same alignments, steps and links as `other`: with the same bounds, the two then leave
    /// the same placements.
    func isRounded(like other: SettledNetwork) -> Bool {
        rounded.count == other.rounded.count
            && zip(rounded.reversed(), other.rounded.reversed()).allSatisfy { $0.atom == $1.atom }
    }
    
    /// The network with the atoms settled onto it: tightened by their differences, checked by its linear relaxation
    /// where it holds links, then tightened in rounds by every alignment, step, link and lattice it holds until nothing
    /// changes. `nil` where no placement is left.
    func settled(_ atoms: [TimeAtom]) -> SettledNetwork? {
        var network = self
        
        return network.settle(atoms) ? network : nil
    }
    
    /// Settles the atoms, derived from the branches at `levels`, onto the network as `settle(_:)` does each.
    mutating func settle(_ atoms: [TimeAtom], derivedFrom levels: DecisionLevels = .none) -> Bool {
        settle(atoms.map { (atom: $0, levels: levels) })
    }
    
    /// Settles the atoms onto the network as `settled(_:)` does; `false` where no placement is left, with the network
    /// then part settled and `conflict` the branches that was derived from.
    mutating func settle(_ atoms: [DerivedAtom]) -> Bool {
        var isChanged = false
        for (atom, levels) in atoms {
            switch atom {
            case let .difference(from, to, most):
                switch matrix.tighten(from: from, to: to, most, derivedFrom: levels) {
                case .emptied:
                    conflict = matrix.levels(from: from, to: from)
                    
                    return false
                    
                case .tightened:
                    isChanged = true
                    
                case .unchanged:
                    break
                }
                
            case let .alignment(node, origin, granularity):
                rounded.append((atom: atom, levels: levels))
                if let lattice = granularity.lattice {
                    let key = LatticeKey(origin: origin, phase: lattice.phase)
                    align([(node: node, levels: levels)], to: key, onStepsOf: lattice.step)
                }
                isChanged = true
                
            case .step, .link:
                rounded.append((atom: atom, levels: levels))
                isChanged = true
                
            case .never:
                conflict = levels
                
                return false
                
            case .unknown:
                break
            }
        }
        // A settled network that no atom changed is settled still.
        guard isChanged else { return true }
        
        guard hasRealPlacement() else { return false }
        
        // Past `tightening_rounds` rounds the network is taken as settled, its bounds still holding in every placement.
        let limits = ResourceLimits.current
        var rounds = 0
        var isTightened = true
        while isTightened {
            // A node bounded on one side alone moves on for ever where no placement is left.
            if rounds == min(SettledNetwork.roundsBeforeHolding, limits[.tighteningRounds]) {
                guard !isUnanchored || hasPlacementWithinPeriod else {
                    conflict = .all
                    
                    return false
                }
            }
            guard rounds < limits[.tighteningRounds] else {
                limits.record([.tighteningRounds])
                break
            }
            
            rounds += 1
            isTightened = false
            for (atom, levels) in rounded {
                switch SettledNetwork.tighten(&matrix, by: atom, derivedFrom: levels) {
                case .emptied:
                    conflict = SettledNetwork.levels(emptying: matrix, by: atom, derivedFrom: levels)
                    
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
                    let aligned = nodes.flatMap { $0.nodes.map(\.node) }
                    conflict = SettledNetwork.levels(emptying: matrix, among: aligned) ?? .all
                    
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
        for link in links {
            for node in [link.from, link.to, link.baseFrom, link.baseTo] where held.insert(node).inserted {
                let range = network.matrix.distance(from: 0, to: node)
                let instant: BigInteger
                if let least = range.least {
                    instant = least.isStrict ? least.value + 1 : least.value
                } else if let most = range.most {
                    instant = most.isStrict ? most.value - 1 : most.value
                } else {
                    instant = 0
                }
                guard
                    let pinned = network.settled([
                        .difference(from: 0, to: node, most: Bound(instant)),
                        .difference(from: node, to: 0, most: Bound(-instant))
                    ])
                else {
                    return nil
                }
                
                network = pinned
            }
        }
        
        return network
    }
    
    /// Whether it has no placement though it is settled: it is left open, and deciding it on the starts refutes it. It
    /// is left as it was; changes must be recorded.
    mutating func isRefutedOnStarts() -> Bool {
        isOpen && decidedOnStarts() == .empty
    }
    
    /// Whether it has a placement on the starts, read over the nodes its alignments, steps and links read, each strong
    /// component held within one period (`heldWithinPeriod(_:)`): by its earliest placement or, where that proves
    /// nothing (`needsBranching`), by branch and bound over its linear relaxation (`RelaxationBranchAndBound`). It is
    /// left as it was; changes must be recorded.
    mutating func decidedOnStarts() -> SearchOutcome {
        placedOnStarts().outcome
    }
    
    /// How far `node` lies after node 0 over placements that put its alignments and steps where some placement of the
    /// network does, which leaves a linear relaxation alone; `nil` where no placement is built for them.
    func placedRange(of node: Int) -> RealRange? {
        guard let network = heldOnStarts() else { return nil }
        
        var relaxation = LinearRelaxation(of: network, reading: [node])
        
        return relaxation.range(from: 0, to: node)
    }
    
    /// Records each change from here on, so that `undo(to:)` can take it back.
    mutating func record() {
        matrix.record()
    }
    
    /// Takes back every change made since `mark`.
    mutating func undo(to mark: SettledMark) {
        matrix.undo(to: mark.matrix)
        rounded = mark.rounded
        lattices = mark.lattices
    }
    
    /// The network projected onto `nodes`, each numbered by its place there, which hold every node its alignments,
    /// steps and links read.
    func projected(onto nodes: [Int]) -> SettledNetwork {
        let numbers = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.element, $0.offset) })
        var network = self
        network.matrix = matrix.projected(onto: nodes)
        network.relaxation = nil
        network.rounded = rounded.map { (atom: $0.atom.renumbered(numbers), levels: $0.levels) }
        network.realPlacement = RealPlacement(instants: Dictionary(
            uniqueKeysWithValues: realPlacement.instants.compactMap { node, instant in
                numbers[node].map { (key: $0, value: instant) }
            }
        ))
        network.lattices = lattices.map { step, lattices in
            (step: step, lattices: lattices.map { key, aligned in
                (
                    key: LatticeKey(origin: numbers[key.origin] ?? key.origin, phase: key.phase),
                    nodes: aligned.map { (node: numbers[$0.node] ?? $0.node, levels: $0.levels) }
                )
            })
        }
        
        return network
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
    
    /// Gives up the storage of the bounds for the next owned network to fill, leaving the network with none.
    mutating func release() {
        matrix.release()
    }
    
    // MARK: - Private
    /// Whether its linear relaxation has a real placement: the last one found where it still meets it, or one the
    /// simplex finds from there.
    private mutating func hasRealPlacement() -> Bool {
        let links = links
        guard !links.isEmpty, !realPlacement.meets(links, in: matrix) else { return true }
        
        // Taken out while it reads the network, so that its storage is not shared.
        var relaxation = self.relaxation ?? LinearRelaxation()
        self.relaxation = nil
        defer { self.relaxation = relaxation }
        
        relaxation.hold(self, reading: [], from: realPlacement)
        guard relaxation.isFeasible() else {
            conflict = relaxation.conflict
            
            return false
        }
        
        realPlacement = relaxation.placement
        
        return true
    }
    
    /// The network with each alignment and step it holds held as some placement of it meets them
    /// (`TimeAtom.held(at:)`): one within its bounds, with the nodes its links read held first or not, or one decided
    /// on the starts. `nil` where none is built.
    private func heldOnStarts() -> SettledNetwork? {
        let atoms = alignmentsAndSteps
        guard !atoms.isEmpty else { return self }
        
        for isPinned in [false, true] {
            guard let built = isPinned ? pinningLinkedNodes() : self else { continue }
            
            for isWhole in [false, true] {
                if
                    let placement = Placement(within: built, isWhole: isWhole),
                    placement.meets(atoms),
                    let network = settled(atoms.flatMap { $0.held(at: placement.instant) })
                {
                    return network
                }
            }
        }
        guard isOpen else { return nil }
        
        var decided = self
        decided.record()
        let (outcome, held) = decided.placedOnStarts()
        
        return outcome == .found ? settled(held) : nil
    }
    
    /// Whether it has a placement on the starts, as `decidedOnStarts()` reads it, and where it has, the differences
    /// that hold its alignments and steps as that one does.
    private mutating func placedOnStarts() -> (outcome: SearchOutcome, held: [TimeAtom]) {
        let search = RelaxationBranchAndBound(atoms: alignmentsAndSteps)
        guard isUnanchored else { return search.decide(&self) }
        
        let nodes = Set([0] + rounded.flatMap(\.atom.nodes)).sorted()
        let network = projected(onto: nodes)
        let components = StrongComponents(of: network.matrix, tying: network.rounded.map(\.atom))
        guard var held = network.heldWithinPeriod(components) else { return (outcome: .empty, held: []) }
        
        let atoms: [TimeAtom]
        if needsBranching {
            held.record()
            let (outcome, found) = RelaxationBranchAndBound(atoms: network.alignmentsAndSteps).decide(&held)
            guard outcome == .found else { return (outcome: outcome, held: []) }
            
            atoms = found
        } else {
            guard let placement = Placement(within: held), placement.meets(network.rounded.map(\.atom)) else {
                return (outcome: .unconfirmed, held: [])
            }
            
            atoms = network.alignmentsAndSteps.flatMap { $0.held(at: placement.instant) }
        }
        let numbers = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.offset, $0.element) })
        
        return (outcome: .found, held: atoms.map { $0.renumbered(numbers) })
    }
    
    /// The common period of the alignments and steps: each reads two instants alike that lie a multiple of it apart.
    private var period: BigInteger {
        rounded.reduce(Periodicity(count: 1, length: 1)) { periodicity, derived in
            switch derived.atom {
            case let .alignment(_, _, granularity):
                return periodicity.common(with: granularity)
                
            case let .step(_, _, _, step):
                return periodicity.common(with: step)
                
            case .difference, .link, .never, .unknown:
                return periodicity
            }
        }.length
    }
    
    /// Whether the network is not left with no placement when each strong component is held within one period.
    private var hasPlacementWithinPeriod: Bool {
        let components = StrongComponents(of: matrix, tying: rounded.map(\.atom))
        
        return components.members.count == 1 || heldWithinPeriod(components) != nil
    }
    
    /// The network without the bounds between its strong components, each but node 0's with its first node held from
    /// node 0 to less than a period after it; `nil` where that leaves no placement. It has one exactly where this
    /// network has: moving a component by periods keeps every alignment, step and link and every distance inside it,
    /// so any placement can be moved into this one, and the components of one of this, taken in their order, can each
    /// be moved far enough to meet the bounds between them.
    private func heldWithinPeriod(_ components: StrongComponents) -> SettledNetwork? {
        let period = period
        let ends = components.members.enumerated().filter { $0.offset != components.anchor }.flatMap { _, nodes in
            [
                TimeAtom.difference(from: nodes[0], to: 0, most: Bound(0)),
                TimeAtom.difference(from: 0, to: nodes[0], most: Bound(period, isStrict: true))
            ]
        }
        
        return holding(matrix.separated(into: components.members)).settled(ends)
    }
    
    /// The most `to` lies after `from` over the placements, where `bound` is the most the bounds give and `least` the
    /// least: the greatest whole instant some placement reaches, or that instant and one, strict, where placements
    /// pass it, as they do where their end is not a whole instant or is not reached. Changes must be recorded.
    private mutating func reached(from: Int, to: Int, within bound: Bound, least: Bound?) -> Bound {
        let top = bound.isStrict ? bound.value - 1 : bound.value
        guard !reaches(top, isStrict: bound.isStrict, from: from, to: to) else { return bound }
        
        var high = bound.value - 1
        // Without a least, steps that double go down until some placement reaches one, which they do where one is not
        // refuted; where every one is, or the search for one stops, the bound stands.
        var low = least?.value
        guard low != nil || !isOpen || [.found, .unconfirmed].contains(decidedOnStarts()) else { return bound }
        
        var step: BigInteger = 1
        while low == nil {
            let candidate = high - step
            if reaches(candidate, isStrict: false, from: from, to: to) {
                low = candidate
            } else {
                high = candidate - 1
                step *= 2
            }
        }
        guard var low, low <= high else { return bound }
        
        while low < high {
            let span = high - low
            let middle = low + span / 2 + span % 2
            if reaches(middle, isStrict: false, from: from, to: to) {
                low = middle
            } else {
                high = middle - 1
            }
        }
        
        return reaches(low, isStrict: true, from: from, to: to) ? Bound(low + 1, isStrict: true) : Bound(low)
    }
    
    /// Whether some placement has `to` at least `value` after `from`, or more where `isStrict`: whether settling the
    /// network held to it leaves one that deciding it on the starts does not refute. Changes must be recorded.
    private mutating func reaches(_ value: BigInteger, isStrict: Bool, from: Int, to: Int) -> Bool {
        let mark = mark
        defer { undo(to: mark) }
        
        guard settle([.difference(from: to, to: from, most: Bound(-value, isStrict: isStrict))]) else { return false }
        
        return !isRefutedOnStarts()
    }
    
    /// Holds `nodes` as aligned to the lattice.
    private mutating func align(_ nodes: [LatticeNode], to key: LatticeKey, onStepsOf step: BigInteger) {
        guard let group = lattices.firstIndex(where: { $0.step == step }) else {
            lattices.append((step: step, lattices: [(key: key, nodes: nodes)]))
            
            return
        }
        guard let lattice = lattices[group].lattices.firstIndex(where: { $0.key == key }) else {
            lattices[group].lattices.append((key: key, nodes: nodes))
            
            return
        }
        
        lattices[group].lattices[lattice].nodes += nodes
    }
    
    /// The branches that a bound from one of `nodes` to itself which leaves no placement was derived from; `nil` where
    /// each may be met.
    private static func levels(emptying matrix: DistanceMatrix, among nodes: [Int]) -> DecisionLevels? {
        nodes.first { matrix.most(from: $0, to: $0)?.isSatisfiable == false }.map { matrix.levels(from: $0, to: $0) }
    }
    
    /// The branches the conflict of the atom, derived from those at `levels`, with the bounds between the nodes it
    /// reads was derived from: those of a cycle it closed, or else its own and those of each bound, where no start is
    /// left.
    private static func levels(
        emptying matrix: DistanceMatrix,
        by atom: TimeAtom,
        derivedFrom levels: DecisionLevels
    ) -> DecisionLevels {
        let nodes = atom.nodes
        
        return SettledNetwork.levels(emptying: matrix, among: nodes) ?? nodes.reduce(levels) { result, from in
            nodes.reduce(result) { $0.union(matrix.levels(from: from, to: $1)) }
        }
    }
    
    /// Tightens the bounds by the atom, derived from the branches at `levels`.
    private static func tighten(
        _ matrix: inout DistanceMatrix,
        by atom: TimeAtom,
        derivedFrom levels: DecisionLevels
    ) -> Tightening {
        switch atom {
        case let .alignment(node, origin, granularity):
            return align(&matrix, node: node, origin: origin, to: granularity, derivedFrom: levels)
            
        case let .step(from, to, origin, step):
            return carry(&matrix, from: from, to: to, origin: origin, through: step, derivedFrom: levels)
            
        case let .link(link):
            return [link, link.crossed, link.reversed, link.crossed.reversed].reduce(.unchanged) { result, link in
                combine(result, narrow(&matrix, by: link, derivedFrom: levels))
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
        to granularity: Granularity,
        derivedFrom levels: DecisionLevels
    ) -> Tightening {
        var result = Tightening.unchanged
        if let least = earliest(of: node, from: origin, in: matrix) {
            guard let start = granularity.ceil(least.value, isStrict: least.isStrict) else { return .emptied }
            
            let read = levels.union(matrix.levels(from: node, to: origin))
            result = combine(result, raise(&matrix, node: node, origin: origin, to: start, derivedFrom: read))
        }
        if let most = matrix.most(from: origin, to: node) {
            guard let start = granularity.floor(most.value, isStrict: most.isStrict) else { return .emptied }
            
            let read = levels.union(matrix.levels(from: origin, to: node))
            result = combine(result, matrix.tighten(from: origin, to: node, Bound(start), derivedFrom: read))
        }
        
        return result
    }
    
    /// Carries bounds through the step: `to` lies between the images of `from`'s bounds, and `from` between the
    /// first and the last start whose image lies within `to`'s, found walking from `from`'s bound or, where it has
    /// none, from a start whose image lies outside `to`'s (`outside(_:isLower:through:)`).
    private static func carry(
        _ matrix: inout DistanceMatrix,
        from: Int,
        to: Int,
        origin: Int,
        through step: GranuleStep,
        derivedFrom levels: DecisionLevels
    ) -> Tightening {
        let source = step.source
        let lower = levels.union(matrix.levels(from: from, to: origin)).union(matrix.levels(from: to, to: origin))
        let upper = levels.union(matrix.levels(from: origin, to: from)).union(matrix.levels(from: origin, to: to))
        // Past `granule_steps` starts the bound is carried to the last start reached, which every placement keeps.
        let limits = ResourceLimits.current
        var result = Tightening.unchanged
        var least: BigInteger?
        if
            let bound = earliest(of: from, from: origin, in: matrix),
            let start = source.ceil(bound.value, isStrict: bound.isStrict),
            let first = step.apply(start)
        {
            result = combine(result, raise(&matrix, node: to, origin: origin, to: first, derivedFrom: lower))
            least = start
        }
        if let bound = earliest(of: to, from: origin, in: matrix) {
            var candidate = least ?? outside(bound, isLower: true, through: step)
            var steps = 0
            while
                let current = candidate,
                let image = step.apply(current),
                isOutside(image, bound, isLower: true),
                limits.allows(steps + 1, within: .granuleSteps)
            {
                steps += 1
                candidate = source.next(current)
            }
            if let candidate {
                result = combine(result, raise(&matrix, node: from, origin: origin, to: candidate, derivedFrom: lower))
            }
        }
        var most: BigInteger?
        if
            let bound = matrix.most(from: origin, to: from),
            let start = source.floor(bound.value, isStrict: bound.isStrict),
            let last = step.apply(start)
        {
            result = combine(result, matrix.tighten(from: origin, to: to, Bound(last), derivedFrom: upper))
            most = start
        }
        if let bound = matrix.most(from: origin, to: to) {
            var candidate = most ?? outside(bound, isLower: false, through: step)
            var steps = 0
            while
                let current = candidate,
                let image = step.apply(current),
                isOutside(image, bound, isLower: false),
                limits.allows(steps + 1, within: .granuleSteps)
            {
                steps += 1
                candidate = source.previous(current)
            }
            if let candidate {
                let bound = Bound(candidate)
                result = combine(result, matrix.tighten(from: origin, to: from, bound, derivedFrom: upper))
            }
        }
        
        return result
    }
    
    /// A start of the step's source whose image lies before `bound`, the least of its image, where `isLower`, or else
    /// after it, the most: the latest start at or before the bound, or the earliest at or after it, moved away from
    /// it while its image does not; `nil` where none is found within `granule_steps` starts.
    private static func outside(_ bound: Bound, isLower: Bool, through step: GranuleStep) -> BigInteger? {
        let source = step.source
        let limits = ResourceLimits.current
        var candidate = isLower ? source.floor(bound.value) : source.ceil(bound.value)
        var steps = 0
        while let current = candidate {
            guard let image = step.apply(current) else { return nil }
            guard !isOutside(image, bound, isLower: isLower) else { return current }
            guard limits.allows(steps + 1, within: .granuleSteps) else { return nil }
            
            steps += 1
            candidate = isLower ? source.previous(current) : source.next(current)
        }
        
        return nil
    }
    
    /// Whether `image` lies before `bound`, a least, where `isLower`, or else after it, a most: outside the bound.
    private static func isOutside(_ image: BigInteger, _ bound: Bound, isLower: Bool) -> Bool {
        let isPast = isLower ? image < bound.value : image > bound.value
        
        return isPast || bound.isStrict && image == bound.value
    }
    
    /// Bounds the link's first distance by the base distance's bounds moved by its range.
    private static func narrow(
        _ matrix: inout DistanceMatrix,
        by link: DifferenceLink,
        derivedFrom levels: DecisionLevels
    ) -> Tightening {
        let narrowings = link.narrowings(in: matrix).map { narrowing in
            (bound: narrowing, levels: matrix.levels(from: narrowing.base.from, to: narrowing.base.to).union(levels))
        }
        
        return narrowings.reduce(.unchanged) { result, narrowing in
            let bound = narrowing.bound
            
            return combine(
                result,
                matrix.tighten(from: bound.from, to: bound.to, bound.most, derivedFrom: narrowing.levels)
            )
        }
    }
    
    /// Two nodes on lattices of one step lie their phases' difference apart and a multiple of the step more where
    /// their origins lie a fixed distance apart, as one origin does from itself; where the distance between the
    /// origins varies, so does that between the nodes, and it is left to the alignments. As many pairs as there are
    /// nodes are closed over one at a time and the rest at once, so that they cost at most twice what one closing over
    /// the nodes does.
    private static func tighten(
        _ matrix: inout DistanceMatrix,
        nodes lattices: [(key: LatticeKey, nodes: [LatticeNode])],
        onStepsOf step: BigInteger
    ) -> Tightening {
        let count = lattices.reduce(0) { $0 + $1.nodes.count }
        var result = Tightening.unchanged
        var shortened = 0
        var rest: [(from: Int, to: Int, most: Bound, levels: DecisionLevels)] = []
        for (key, nodes) in lattices {
            for (otherKey, others) in lattices {
                guard let lattice = difference(from: key, to: otherKey, onStepsOf: step, in: matrix) else { continue }
                
                let origins = matrix.levels(from: key.origin, to: otherKey.origin)
                    .union(matrix.levels(from: otherKey.origin, to: key.origin))
                for (first, firstLevels) in nodes {
                    for (second, secondLevels) in others where first != second {
                        guard let most = matrix.most(from: first, to: second) else { continue }
                        
                        let bound = lattice.rounded(most)
                        guard bound.isTighter(than: most) else { continue }
                        
                        let read = origins.union(firstLevels).union(secondLevels)
                            .union(matrix.levels(from: first, to: second))
                        guard shortened < count else {
                            rest.append((from: first, to: second, most: bound, levels: read))
                            continue
                        }
                        
                        shortened += 1
                        result = combine(result, matrix.tighten(from: first, to: second, bound, derivedFrom: read))
                        guard result != .emptied else { return result }
                    }
                }
            }
        }
        
        return combine(result, matrix.tighten(rest))
    }
    
    /// The distances a node of the lattice `second` may lie after one of `first`: the origins' fixed distance plus
    /// the phases' difference, and a multiple of `step`; `nil` where the origins lie no fixed distance apart.
    private static func difference(
        from first: LatticeKey,
        to second: LatticeKey,
        onStepsOf step: BigInteger,
        in matrix: DistanceMatrix
    ) -> Lattice? {
        var distance: BigInteger = 0
        if first.origin != second.origin {
            guard let only = matrix.distance(from: first.origin, to: second.origin).only else { return nil }
            
            distance = only
        }
        let phase = distance - distance.flooredDivision(by: step) * step + second.phase - first.phase
        
        return Lattice(step: step, phase: phase)
    }
    
    /// The least `node` lies after `origin`.
    private static func earliest(of node: Int, from origin: Int, in matrix: DistanceMatrix) -> Bound? {
        matrix.distance(from: origin, to: node).least
    }
    
    private static func raise(
        _ matrix: inout DistanceMatrix,
        node: Int,
        origin: Int,
        to least: BigInteger,
        derivedFrom levels: DecisionLevels
    ) -> Tightening {
        matrix.tighten(from: node, to: origin, Bound(-least), derivedFrom: levels)
    }
    
    private static func combine(_ first: Tightening, _ second: Tightening) -> Tightening {
        if first == .emptied || second == .emptied {
            return .emptied
        }
        
        return first == .tightened || second == .tightened ? .tightened : .unchanged
    }
}
