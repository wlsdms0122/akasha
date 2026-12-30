//
//  ComponentNetwork.swift
//  Akasha
//

/// The placements the time constraints of one component of a `TimeNetwork` allow, its nodes numbered within it and
/// node 0 being 0: a simple temporal network, tightened until nothing changes and searched over the disjunctions of the
/// rest one child at a time. Each tightening holds in every placement and differences and links are decided exactly,
/// but the bounds may admit no placement on the granules. A definition's nodes stand for no choice of a history, so a
/// search branches on it only where the bounds rule out its first child.
struct ComponentNetwork: Hashable {
    // MARK: - Property
    let nodeCount: Int
    /// The atoms outside every disjunction, but for the differences `bounds` stands for.
    let fixed: [TimeAtom]
    /// Each disjunction outside every other.
    let choices: [SearchChoice]
    /// The nodes the constraints define (`TimeConstraint.defined`).
    let defined: [Int]
    
    /// The network settled under the atoms outside every disjunction but those `added` holds; `nil` where they leave no
    /// placement.
    private let base: SettledNetwork?
    /// The bounds that stand for the differences a projection leaves out of `fixed`; `nil` where `fixed` holds each.
    private let bounds: DistanceMatrix?
    /// The nodes past `base`'s and the atoms outside every disjunction that added constraints bring, settled onto a
    /// grown copy of `base` where the network is searched, so that the search owns the bounds it settles branches onto.
    private let added: (nodes: Int, atoms: [TimeAtom])
    /// Whether every atom of the constraints is linear (`TimeAtom.isLinear`).
    let holdsLinearAtoms: Bool
    private let memo = SearchMemo()
    
    /// Whether a placement is found, none is left, the search stops before either, or no network it settles leaves a
    /// placement found.
    var outcome: SearchOutcome {
        let (found, stop) = searched(isWitness: true)
        
        return memo.outcome(under: ResourceLimits.current) {
            let outcome = outcome(of: found, isComplete: stop == nil)
            guard outcome == .unconfirmed, let certain else { return outcome }
            
            return certain.isSettled(where: certain.isPlaced) ? .found : .unconfirmed
        }
    }
    
    /// Whether a placement may be left: a search stopped at the `visits` limit, or a network settled, counts as leaving
    /// one.
    var hasHistory: Bool {
        let (found, stop) = searched(isWitness: true)
        
        return stop != nil || !found.isEmpty
    }
    
    /// Node 0 and the nodes the choices and the atoms of `fixed` but differences read, ascending.
    var heldNodes: [Int] {
        let atoms = fixed.filter { !$0.isDifference }
        
        return Set([0] + atoms.flatMap(\.nodes) + choices.flatMap(\.nodes)).sorted()
    }
    
    /// The network settled under the atoms outside every disjunction; `nil` where they leave no placement.
    var root: SettledNetwork? {
        guard var root = base?.grown(by: added.nodes) else { return nil }
        
        return root.settle(added.atoms) ? root : nil
    }
    
    /// Whether no atom, nor any atom of a child of a choice, is `.unknown`, which no placement is known to meet.
    private var holdsKnownAtoms: Bool {
        !fixed.contains(where: \.isUnknown)
            && choices.allSatisfy { $0.disjuncts.allSatisfy { !$0.atoms.contains(where: \.isUnknown) } }
    }
    
    /// The network with every `.unknown` failing, so that its placements are those known to meet every constraint;
    /// `nil` where an atom outside every disjunction is one, as none then is.
    var certain: ComponentNetwork? {
        guard !fixed.contains(where: \.isUnknown) else { return nil }
        guard !holdsKnownAtoms else { return self }
        
        let choices = choices.map(\.certain)
        
        return ComponentNetwork(
            nodeCount: nodeCount,
            base: base,
            bounds: bounds,
            added: added,
            fixed: fixed,
            choices: choices,
            defined: defined,
            holdsLinearAtoms: Self.areLinear(fixed, choices)
        )
    }
    
    // MARK: - Initializer
    init(nodeCount: Int, fixed: [TimeAtom], choices: [SearchChoice], defined: [Int]) {
        self.init(
            nodeCount: nodeCount,
            base: SettledNetwork(count: nodeCount).settled(fixed),
            bounds: nil,
            added: (nodes: 0, atoms: []),
            fixed: fixed,
            choices: choices,
            defined: defined,
            holdsLinearAtoms: Self.areLinear(fixed, choices)
        )
    }
    
    /// The network whose placements are those of `networks`, at least one, each of `nodeCount` nodes: the one, or a
    /// choice among them.
    init(nodeCount: Int, joining networks: [SettledNetwork]) {
        guard networks.count == 1 else {
            let ways = networks.map { TimeFormula.conjunction($0.atoms.map(TimeFormula.atom)) }
            let choice = SearchChoice(ways, isDefinition: false)
            self.init(nodeCount: nodeCount, fixed: [], choices: [choice], defined: [])
            
            return
        }
        
        let fixed = networks[0].rounding
        self.init(
            nodeCount: nodeCount,
            base: networks[0],
            bounds: networks[0].matrix,
            added: (nodes: 0, atoms: []),
            fixed: fixed,
            choices: [],
            defined: [],
            holdsLinearAtoms: Self.areLinear(fixed, [])
        )
    }
    
    private init(
        nodeCount: Int,
        base: SettledNetwork?,
        bounds: DistanceMatrix?,
        added: (nodes: Int, atoms: [TimeAtom]),
        fixed: [TimeAtom],
        choices: [SearchChoice],
        defined: [Int],
        holdsLinearAtoms: Bool
    ) {
        self.nodeCount = nodeCount
        self.base = base
        self.bounds = bounds
        self.added = added
        self.fixed = fixed
        self.choices = choices
        self.defined = defined
        self.holdsLinearAtoms = holdsLinearAtoms
    }
    
    // MARK: - Public
    /// Whether both hold the same constraints over the same bounds, so that a search over either is the other's.
    static func == (network: ComponentNetwork, other: ComponentNetwork) -> Bool {
        network.nodeCount == other.nodeCount
            && network.base == other.base
            && network.bounds == other.bounds
            && network.added == other.added
            && network.fixed == other.fixed
            && network.choices == other.choices
            && network.defined == other.defined
    }
    
    /// By its size alone, as few networks are held together and the constraints added to one tell its searches apart.
    func hash(into hasher: inout Hasher) {
        hasher.combine(nodeCount)
    }
    
    /// The atoms outside every disjunction of the constraints, and each disjunction outside every other as a choice; a
    /// definition's disjunction is a definition's choice.
    static func split(_ constraints: [TimeConstraint]) -> (atoms: [TimeAtom], choices: [SearchChoice]) {
        var atoms: [TimeAtom] = []
        var choices: [SearchChoice] = []
        for constraint in constraints {
            if !constraint.defined.isEmpty, case let .disjunction(disjuncts) = constraint.formula {
                choices.append(SearchChoice(disjuncts, isDefinition: true))
                continue
            }
            
            let split = split(constraint.formula)
            atoms += split.atoms
            choices += split.choices
        }
        
        return (atoms: atoms, choices: choices)
    }
    
    /// Whether the formula is not ruled out by the bounds: every child of a conjunction allowed and every two of its
    /// differences allowed together, and some child of a disjunction.
    static func isAllowed(_ formula: TimeFormula, in matrix: some DistanceBounds) -> Bool {
        switch formula {
        case let .atom(atom):
            return isAllowed(atom, in: matrix)
            
        case let .conjunction(children):
            return children.allSatisfy { isAllowed($0, in: matrix) } && areAllowedInPairs(children, in: matrix)
            
        case let .disjunction(children):
            return children.contains { isAllowed($0, in: matrix) }
        }
    }
    
    /// Whether no two differences among the children close a negative cycle with the distance graph of the bounds
    /// (`DistanceMatrix.allows(_:and:)`), a cycle settling them would find: O(k^2) lookups for k differences, where
    /// settling closes the matrix. A cycle through three differences or more, or through an alignment, step or link,
    /// is left to settling.
    static func areAllowedInPairs(_ children: [TimeFormula], in matrix: some DistanceBounds) -> Bool {
        for (index, child) in children.enumerated() {
            guard case let .atom(.difference(from, to, most)) = child else { continue }
            
            for earlier in children[..<index] {
                guard case let .atom(.difference(earlierFrom, earlierTo, earlierMost)) = earlier else { continue }
                guard
                    matrix.allows(
                        (from: earlierFrom, to: earlierTo, most: earlierMost),
                        and: (from: from, to: to, most: most)
                    )
                else {
                    return false
                }
            }
        }
        
        return true
    }
    
    /// Whether the atom is not ruled out by the bounds on its own: a difference that closes a cycle no placement meets,
    /// a link whose narrowing does, or a number past `Int`'s range. Alignments and steps are left to settling, and a
    /// condition the atoms cannot state is taken as met.
    static func isAllowed(_ atom: TimeAtom, in matrix: some DistanceBounds) -> Bool {
        switch atom {
        case let .difference(from, to, most):
            return matrix.allows(from: from, to: to, most)
            
        case let .link(link):
            return [link, link.crossed, link.reversed, link.crossed.reversed].allSatisfy { link in
                link.narrowings(in: matrix).allSatisfy { matrix.allows(from: $0.from, to: $0.to, $0.most) }
            }
            
        case .alignment, .step, .unknown:
            return true
            
        case .never:
            return false
        }
    }
    
    /// The branches that rule out a formula the bounds do not allow was derived from: those of the bounds `isAllowed`
    /// finds it ruled out by, its first child ruled out where it is a conjunction.
    static func levels(rulingOut formula: TimeFormula, in matrix: DistanceMatrix) -> DecisionLevels {
        switch formula {
        case let .atom(atom):
            return levels(rulingOut: atom, in: matrix)
            
        case let .conjunction(children):
            if let child = children.first(where: { !isAllowed($0, in: matrix) }) {
                return levels(rulingOut: child, in: matrix)
            }
            
            return levels(rulingOutPairOf: children, in: matrix)
            
        case let .disjunction(children):
            return children.reduce(.none) { $0.union(levels(rulingOut: $1, in: matrix)) }
        }
    }
    
    /// Whether the bounds already meet the formula: each atom a difference they hold, every child of a conjunction met
    /// and some child of a disjunction.
    static func isMet(_ formula: TimeFormula, in matrix: some DistanceBounds) -> Bool {
        switch formula {
        case let .atom(.difference(from, to, most)):
            return matrix.entails(from: from, to: to, most)
            
        case .atom:
            return false
            
        case let .conjunction(children):
            return children.allSatisfy { isMet($0, in: matrix) }
            
        case let .disjunction(children):
            return children.contains { isMet($0, in: matrix) }
        }
    }
    
    /// The network under each choice of children the bounds leave open that leaves a placement. A search that finds
    /// more than `solutions` of them, or stops, leaves choices unvisited whose placements may lie outside every one
    /// found, so the network without the choices, which holds in every placement, then holds them all with those found.
    func solutions() -> ComponentSolutions {
        let (found, stop) = searched(isWitness: false)
        
        return solutions(of: found, stop: stop)
    }
    
    /// The solutions with none listed, held by the network without the choices as those a cut search leaves are.
    func unlistedSolutions() -> ComponentSolutions {
        ComponentSolutions(found: [], network: self, cut: (outer: root.map { [$0] } ?? [], limit: .solutions))
    }
    
    /// The solutions, and the outcome of the search for them.
    func searched() -> (solutions: ComponentSolutions, outcome: SearchOutcome) {
        let (found, stop) = searched(isWitness: false)
        let outcome = outcome(of: found, isComplete: stop == nil)
        
        return (solutions: solutions(of: found, stop: stop), outcome: outcome)
    }
    
    /// Every solution, each the network under one choice of the children left open that leaves a placement, whose
    /// placements together are exactly the network's on every node but the defined nodes, where it holds differences
    /// alone; `nil` where the search finds more than `solutions` of them or stops, as choices are then left unvisited.
    func exhaustiveSolutions() -> ComponentSolutions? {
        let (found, stop) = searched(isWitness: false)
        if let stop {
            ResourceLimits.current.record([stop])
            
            return nil
        }
        
        return ComponentSolutions(found: found.all, network: self)
    }
    
    /// How far `to` lies after `from` over every solution, each as `restriction` gives it, from `known`, a range some
    /// solutions reach, within `outer`, one none passes. A witness search held past a bound, the range's own end and
    /// halfway to the end of `outer` by turns, finds a network that holds solutions alone, as its bounds meet every
    /// choice it leaves, and the range joins what it reaches; where it finds none, `outer` is drawn in to the bound.
    /// Where one halfway stops, it is `outer` as drawn in so far, with the limit.
    func distance(
        from: Int,
        to: Int,
        restricted restriction: SolutionRestriction,
        joining known: DistanceRange?,
        within outer: DistanceRange
    ) -> (range: DistanceRange?, stop: ResourceLimit?) {
        // Each end as how far one node lies after the other: `to` after `from`, and `from` after `to`.
        let ends = [(from: from, to: to), (from: to, to: from)]
        var ceilings = [outer.most, outer.least?.negated]
        var range = known
        // Whether the next bound is the range's own end, and whether one is still held there, as none stopped there.
        var isAtEnd = true
        var isEndSearched = true
        while true {
            var bounds: [Bound?] = [nil, nil]
            if let range {
                for (end, reached) in [range.most, range.least?.negated].enumerated() {
                    guard let reached, reached.isTighter(than: ceilings[end]) else { continue }
                    
                    bounds[end] = isAtEnd ? reached : reached.halfway(to: ceilings[end])
                }
                guard bounds.contains(where: { $0 != nil }) else { return (range: range, stop: nil) }
            }
            
            let past = zip(ends, bounds).compactMap { end, bound in
                bound.map { bound in
                    TimeFormula.atom(.difference(
                        from: end.to,
                        to: end.from,
                        most: Bound(-bound.value, isStrict: !bound.isStrict)
                    ))
                }
            }
            let choices = [restriction.choice] + (past.isEmpty ? [] : [SearchChoice(past, isDefinition: false)])
            let held = searched(isWitness: true, choosing: choices) { _ in true }
            let wasAtEnd = range != nil && isAtEnd
            isEndSearched = isEndSearched && !(wasAtEnd && held.stop != nil)
            isAtEnd = isEndSearched && !wasAtEnd
            if let network = held.found.all.first {
                let reached = network.distance(from: from, to: to)
                range = range?.joined(with: reached) ?? reached
                
                continue
            }
            if let stop = held.stop {
                guard !wasAtEnd else { continue }
                
                return (range: DistanceRange(least: ceilings[1]?.negated, most: ceilings[0]), stop: stop)
            }
            guard range != nil else { return (range: nil, stop: nil) }
            
            for end in bounds.indices where bounds[end] != nil {
                ceilings[end] = bounds[end]
            }
        }
    }
    
    /// How far `node` lies after node 0 over placements of the first alternative the search settles that has some, held
    /// on the starts they share (`SettledNetwork.placedRange(of:)`); `nil` where it finds none. Each `.unknown` is
    /// taken as met.
    func placedRange(of node: Int) -> RealRange? {
        var range: RealRange?
        _ = isSettled { network in
            range = network.placedRange(of: node)
            
            return range != nil
        }
        
        return range
    }
    
    /// The network with `nodes` more and the atoms, choices and definitions added, settled onto this one. Where this
    /// network leaves a placement, a branch that leaves none fails on the added constraints, so the search branches on
    /// their choices first; their definitions, whose first child reads the nodes it defines alone, after this one's.
    func adding(nodes: Int, fixed: [TimeAtom], choices: [SearchChoice], defined: [Int]) -> ComponentNetwork {
        ComponentNetwork(
            nodeCount: nodeCount + nodes,
            base: root,
            bounds: bounds,
            added: (nodes: nodes, atoms: fixed),
            fixed: fixed + self.fixed,
            choices: choices.filter { !$0.isDefinition } + self.choices + choices.filter(\.isDefinition),
            defined: defined + self.defined,
            holdsLinearAtoms: holdsLinearAtoms && Self.areLinear(fixed, choices)
        )
    }
    
    /// The network with the components of `others` joined to it, each numbered as `numbers` gives each of its nodes by
    /// its number there, and `nodes` more nodes, and the atoms, choices and definitions added, settled onto this one as
    /// `adding(nodes:fixed:choices:defined:)` settles them.
    func joining(
        _ others: [(network: ComponentNetwork, numbers: [Int])],
        nodes: Int,
        fixed: [TimeAtom],
        choices: [SearchChoice],
        defined: [Int]
    ) -> ComponentNetwork {
        var fixed = fixed
        var choices = choices
        var defined = defined
        for other in others {
            let numbers = Dictionary(uniqueKeysWithValues: other.numbers.enumerated().map { ($0.offset, $0.element) })
            fixed += (other.network.fixed + (other.network.bounds?.differences ?? [])).map { $0.renumbered(numbers) }
            choices += other.network.choices.map { $0.renumbered(numbers) }
            defined += other.network.defined.compactMap { numbers[$0] }
        }
        
        return adding(nodes: nodes, fixed: fixed, choices: choices, defined: defined)
    }
    
    /// The choices the places of nodes may be read without (`ChoiceElimination`); `nil` where it leaves no placement.
    func choiceElimination() -> ChoiceElimination? {
        root.map { ChoiceElimination(of: choices, in: $0) }
    }
    
    /// The network without the choices at `places`.
    func leavingOut(_ places: Set<Int>) -> ComponentNetwork {
        let choices = choices.enumerated().filter { !places.contains($0.offset) }.map(\.element)
        
        return ComponentNetwork(
            nodeCount: nodeCount,
            base: base,
            bounds: bounds,
            added: added,
            fixed: fixed,
            choices: choices,
            defined: defined,
            holdsLinearAtoms: Self.areLinear(fixed, choices)
        )
    }
    
    /// The network projected onto `nodes`, each numbered by its place there, which hold `heldNodes`
    /// (`ComponentProjection`); `nil` where the atoms outside every disjunction leave no placement.
    func projected(onto nodes: [Int]) -> ComponentNetwork? {
        guard let network = root?.projected(onto: nodes) else { return nil }
        
        let numbers = Dictionary(uniqueKeysWithValues: nodes.enumerated().map { ($0.element, $0.offset) })
        
        return ComponentNetwork(
            nodeCount: nodes.count,
            base: network,
            bounds: network.matrix,
            added: (nodes: 0, atoms: []),
            fixed: fixed.filter { !$0.isDifference }.map { $0.renumbered(numbers) },
            choices: choices.map { $0.renumbered(numbers) },
            defined: defined.compactMap { numbers[$0] },
            holdsLinearAtoms: holdsLinearAtoms
        )
    }
    
    /// The projection with the nodes of `border` more, bounded as it gives.
    func bordered(by border: MatrixBorder) -> ComponentNetwork {
        let bounds = bounds?.bordered(by: border)
        
        return ComponentNetwork(
            nodeCount: nodeCount + border.count,
            base: bounds.flatMap { base?.holding($0) },
            bounds: bounds,
            added: (nodes: 0, atoms: []),
            fixed: fixed,
            choices: choices,
            defined: defined,
            holdsLinearAtoms: holdsLinearAtoms
        )
    }
    
    // MARK: - Private
    /// Whether every atom, and every atom of every child of the choices, is a difference or a link.
    private static func areLinear(_ atoms: [TimeAtom], _ choices: [SearchChoice]) -> Bool {
        atoms.allSatisfy(\.isLinear)
            && choices.allSatisfy { $0.disjuncts.allSatisfy { $0.atoms.allSatisfy(\.isLinear) } }
    }
    
    /// The branches that rule out the children of the choice but those `allowed` was derived from.
    private static func levels(
        rulingOutOf choice: SearchChoice,
        but allowed: [Bool],
        in matrix: DistanceMatrix
    ) -> DecisionLevels {
        guard matrix.isDerivedFromBranches else { return .none }
        
        return zip(choice.disjuncts, allowed).reduce(.none) { result, child in
            child.1 ? result : result.union(levels(rulingOut: child.0, in: matrix))
        }
    }
    
    /// The branches the bounds that rule out the atom were derived from.
    private static func levels(rulingOut atom: TimeAtom, in matrix: DistanceMatrix) -> DecisionLevels {
        switch atom {
        case let .difference(from, to, _):
            return matrix.levels(from: to, to: from)
            
        case let .link(link):
            let narrowings = [link, link.crossed, link.reversed, link.crossed.reversed]
                .flatMap { $0.narrowings(in: matrix) }
            guard
                let broken = narrowings.first(where: { !matrix.allows(from: $0.from, to: $0.to, $0.most) })
            else {
                return .all
            }
            
            return matrix.levels(from: broken.base.from, to: broken.base.to)
                .union(matrix.levels(from: broken.to, to: broken.from))
            
        case .alignment, .step, .unknown, .never:
            return .none
        }
    }
    
    /// The branches the bounds that close a cycle with two differences among the children were derived from
    /// (`areAllowedInPairs(_:in:)`).
    private static func levels(rulingOutPairOf children: [TimeFormula], in matrix: DistanceMatrix) -> DecisionLevels {
        for (index, child) in children.enumerated() {
            guard case let .atom(.difference(from, to, _)) = child else { continue }
            
            for earlier in children[..<index] where !areAllowedInPairs([earlier, child], in: matrix) {
                guard case let .atom(.difference(earlierFrom, earlierTo, _)) = earlier else { continue }
                
                return matrix.levels(from: earlierTo, to: from).union(matrix.levels(from: to, to: earlierFrom))
            }
        }
        
        return .all
    }
    
    /// The atoms outside every disjunction of the formula, and each disjunction outside every other as a choice.
    private static func split(_ formula: TimeFormula) -> (atoms: [TimeAtom], choices: [SearchChoice]) {
        let conjuncts = formula.conjuncts()
        
        return (atoms: conjuncts.atoms, choices: conjuncts.disjunctions.map { SearchChoice($0, isDefinition: false) })
    }
    
    /// The networks the search settles, and the limit it stopped at before visiting every choice. With `isWitness`, it
    /// stops at the first and does not branch on a choice one of whose children the bounds already meet, as a placement
    /// under any child is one under that child too; the networks found then only witness that a placement may be left,
    /// and the limit is recorded. Without, each is held as its changes over the root, as many may be, and the limit is
    /// left to what reads them. Each runs once for the work running now (`SearchMemo`).
    private func searched(isWitness: Bool) -> (found: FoundNetworks, stop: ResourceLimit?) {
        let (found, stop) = memo.searched(isWitness: isWitness, under: ResourceLimits.current) {
            searched(isWitness: isWitness, choosing: []) { _ in true }
        }
        if isWitness, let stop {
            ResourceLimits.current.record([stop])
        }
        
        return (found: found, stop: stop)
    }
    
    /// Whether the search settles a network that meets `predicate`, passing over those that do not; the limit it stops
    /// at is recorded.
    private func isSettled(where predicate: (SettledNetwork) -> Bool) -> Bool {
        let (found, stop) = searched(isWitness: true, choosing: [], accepting: predicate)
        if let stop {
            ResourceLimits.current.record([stop])
        }
        
        return !found.isEmpty
    }
    
    /// The search `searched(isWitness:)` runs, over the network held to `choices` too. A search for a witness passes
    /// over each network it settles that `isAccepted` does not take.
    private func searched(
        isWitness: Bool,
        choosing choices: [SearchChoice],
        accepting isAccepted: (SettledNetwork) -> Bool
    ) -> (found: FoundNetworks, stop: ResourceLimit?) {
        guard var network = base?.owned(growingBy: added.nodes), network.settle(added.atoms) else {
            return (found: FoundNetworks(start: nil), stop: nil)
        }
        defer { network.release() }
        
        network.record()
        let isFinding = !isWitness
        var found = FoundNetworks(start: isFinding ? network.matrix.unrecorded : nil)
        var visits = 0
        let defined = Set(defined)
        var stop: ResourceLimit?
        _ = search(
            &network,
            choices: choices + self.choices,
            compared: !isFinding || defined.isEmpty ? nil : (0..<network.matrix.count).filter { !defined.contains($0) },
            isWitness: isWitness,
            isAccepted: isAccepted,
            found: &found,
            visits: &visits,
            stop: &stop
        )
        
        return (found: found, stop: stop)
    }
    
    /// A search that visits every choice and settles no network leaves no placement, and one that stops before and has
    /// settled none stopped at the `visits` limit. A placement is found where one built within a network settled meets
    /// every constraint.
    private func outcome(of found: FoundNetworks, isComplete: Bool) -> SearchOutcome {
        guard !found.isEmpty else { return isComplete ? .empty : .stopped }
        
        return found.contains(where: isPlaced) ? .found : .unconfirmed
    }
    
    /// A search that stops before visiting every choice leaves choices unvisited, so the root holds them all with those
    /// found.
    private func solutions(of found: FoundNetworks, stop: ResourceLimit?) -> ComponentSolutions {
        let solutions = found.all
        guard let stop else { return ComponentSolutions(found: solutions, network: self) }
        
        return ComponentSolutions(
            found: solutions,
            network: self,
            cut: (outer: root.map { [$0] } ?? [], limit: stop)
        )
    }
    
    /// Whether a placement built within the network, or within it with the nodes its links read held first, read finely
    /// or in whole granules, meets every constraint; a fine one may leave a node between two instants where a link
    /// fails, and holding linked nodes may leave one no whole instant. Where no atom is `.unknown`, none is built for a
    /// network settled under differences and links alone, which has a real placement (`SettledNetwork.isLinear`), and
    /// one left open (`SettledNetwork.isOpen`) is decided on the starts.
    private func isPlaced(_ network: SettledNetwork) -> Bool {
        if holdsLinearAtoms || network.isLinear && !network.holdsDifferencesAlone && holdsKnownAtoms {
            return true
        }
        
        for isPinned in [false, true] {
            guard let built = isPinned ? network.pinningLinkedNodes() : network else { continue }
            
            for isWhole in [false, true] {
                if let placement = Placement(within: built, isWhole: isWhole), isMet(by: placement) {
                    return true
                }
            }
        }
        guard network.isOpen, holdsKnownAtoms else { return false }
        
        var decided = network
        decided.record()
        
        return decided.decidedOnStarts() == .found
    }
    
    private func isMet(by placement: Placement) -> Bool {
        placement.meets(fixed)
            && bounds.map { placement.meets($0) } != false
            && choices.allSatisfy { $0.disjuncts.contains(where: placement.meets) }
    }
    
    /// Whether every choice below was visited: `false` where a placement past `solutions` is found, the visits run out,
    /// or, with `isWitness`, a network accepted is found. Branches are settled onto `network` and the open choices in
    /// place and undone, held on a stack of `SearchFrame`s; a conflict not derived from a branch leaves none under its
    /// other children, which are passed over. Children whose every way reads `.unknown` go last. Definitions left alone
    /// are settled to their first child, or the first in conflict is branched on.
    private func search(
        _ network: inout SettledNetwork,
        choices: [SearchChoice],
        compared: [Int]?,
        isWitness: Bool,
        isAccepted: (SettledNetwork) -> Bool,
        found: inout FoundNetworks,
        visits: inout Int,
        stop: inout ResourceLimit?
    ) -> Bool {
        let limits = ResourceLimits.current
        // The choices branched on, the innermost last, and whether a visit is to be made next.
        var frames: [SearchFrame] = []
        var open = TrailedChoices(new: choices, isWeighing: isWitness)
        var isVisiting = true
        var agenda = ChoiceAgenda()
        while true {
            // The branches a conflict was derived from; every one where a network was settled, as others may be too.
            var conflict = DecisionLevels.all
            if isVisiting {
                isVisiting = false
                guard visits + 1 <= limits[.visits] else {
                    stop = .visits
                    
                    return false
                }
                
                visits += 1
                if let found = propagate(&network, choices: &open, agenda: &agenda) {
                    conflict = found
                    for (level, frame) in frames.enumerated() where conflict.contains(level) {
                        open.weigh(frame.origin)
                    }
                } else {
                    if let slot = open.next() {
                        // A child that holds `.unknown` in every way places no proof, so the others are tried first.
                        let disjuncts = open.choice(at: slot).disjuncts
                        let ordered = disjuncts.filter { !$0.isLoose } + disjuncts.filter(\.isLoose)
                        let (levels, origin) = (open.levels(at: slot), open.origin(at: slot))
                        open.remove(at: slot)
                        var frame = SearchFrame(
                            disjuncts: ordered,
                            levels: levels,
                            origin: origin,
                            left: open.mark,
                            tracked: agenda.mark
                        )
                        isVisiting = branch(&network, at: frames.count, of: &frame, adding: &open)
                        conflict = frame.levels
                        if isVisiting {
                            frames.append(frame)
                            
                            continue
                        }
                    } else {
                        let choices = open.entries.map(\.choice)
                        if !choices.isEmpty {
                            let mark = network.mark
                            let falsity = Self.split(.conjunction(choices.map { $0.disjuncts[0] }))
                            if !falsity.choices.isEmpty || !network.settle(falsity.atoms) {
                                network.undo(to: mark)
                                open.branch(at: Self.conflicting(choices, in: &network))
                                isVisiting = true
                                
                                continue
                            }
                        }
                        let isBounded = compared.map { found.contains(bounding: $0, as: network) } ?? false
                        let isLeft = !isBounded && !network.isRefutedOnStarts()
                        if isLeft, !isWitness || isAccepted(network.unrecorded) {
                            guard isWitness || found.count + 1 <= limits[.solutions] else {
                                stop = .solutions
                                
                                return false
                            }
                            
                            found.append(network)
                            guard !isWitness else { return false }
                        }
                    }
                }
            }
            // The visit made every choice below it: the last branch the conflict was derived from is made again.
            while !isVisiting {
                guard var frame = frames.popLast() else { return true }
                
                if let mark = frame.mark {
                    network.undo(to: mark)
                    agenda.undo(to: frame.tracked)
                    open.undo(to: frame.left)
                }
                guard conflict.contains(frames.count) else { continue }
                
                frame.fail(by: conflict, at: frames.count)
                isVisiting = branch(&network, at: frames.count, of: &frame, adding: &open)
                conflict = frame.levels
                if isVisiting {
                    frames.append(frame)
                }
            }
        }
    }
    
    /// Settles the next child of the frame's choice, branched on at `level`, that leaves a placement, its disjunctions
    /// added to the open choices; `false` where none is left, `frame.levels` then being the branches that was derived
    /// from.
    private func branch(
        _ network: inout SettledNetwork,
        at level: Int,
        of frame: inout SearchFrame,
        adding open: inout TrailedChoices
    ) -> Bool {
        while let disjunct = frame.advance() {
            let branch = Self.split(disjunct)
            let mark = network.mark
            if network.settle(branch.atoms, derivedFrom: DecisionLevels(level)) {
                frame.mark = mark
                open.add(branch.choices, from: frame.origin, derivedFrom: DecisionLevels(level))
                
                return true
            }
            frame.fail(by: network.conflict, at: level)
            open.weigh(frame.origin)
            network.undo(to: mark)
        }
        
        return false
    }
    
    /// The first definition of `open` whose first child, settled after those before it, makes a choice or leaves no
    /// placement, which is then branched on alone while the others may still be left to theirs; `nil` where none
    /// does. The network is left as it was.
    private static func conflicting(_ open: [SearchChoice], in network: inout SettledNetwork) -> Int? {
        let mark = network.mark
        defer { network.undo(to: mark) }
        
        for (index, choice) in open.enumerated() {
            let first = split(choice.disjuncts[0])
            guard first.choices.isEmpty, network.settle(first.atoms) else { return index }
        }
        
        return nil
    }
    
    /// Drops the children the bounds rule out, and settles each choice left with one child onto the network, its
    /// disjunctions added as choices, until none is; also drops each choice one of whose children the bounds meet, as
    /// every placement within them then meets it. Where a choice is left with no child or settling leaves no placement,
    /// it is the branches that was derived from, with the network and the choices then part changed. A choice checked
    /// where no cell its check reads has changed since is kept as it is, unchecked.
    private func propagate(
        _ network: inout SettledNetwork,
        choices: inout TrailedChoices,
        agenda: inout ChoiceAgenda
    ) -> DecisionLevels? {
        while true {
            // Each check reads cells of the bounds alone, so where none has changed, it would keep it as it is.
            agenda.startScan(since: choices.checked, in: network.matrix)
            let due = choices.startCheck(changed: agenda.changed, checked: network.matrix.mark)
            var forced: [SettledNetwork.DerivedAtom] = []
            var opened: [(choices: [SearchChoice], origin: Int, levels: DecisionLevels)] = []
            for slot in due {
                let choice = choices.choice(at: slot)
                if choice.disjuncts.contains(where: { Self.isMet($0, in: network.matrix) }) {
                    choices.remove(at: slot)
                    continue
                }
                
                // A choice whose every child is allowed is kept as it is, as most are.
                var kept = choice
                var ruling = DecisionLevels.none
                if let ruled = choice.disjuncts.firstIndex(where: { !Self.isAllowed($0, in: network.matrix) }) {
                    let allowed = choice.disjuncts.indices.map { index in
                        index < ruled || index > ruled && Self.isAllowed(choice.disjuncts[index], in: network.matrix)
                    }
                    kept = choice.keeping(allowed)
                    ruling = Self.levels(rulingOutOf: choice, but: allowed, in: network.matrix)
                }
                let left = kept.disjuncts
                let levels = choices.levels(at: slot).union(ruling)
                switch left.count {
                case 0:
                    return levels
                    
                case 1:
                    choices.remove(at: slot)
                    let branch = Self.split(left[0])
                    forced += branch.atoms.map { (atom: $0, levels: levels) }
                    opened.append((choices: branch.choices, origin: choices.origin(at: slot), levels: levels))
                    
                default:
                    let number = choices.number(at: slot)
                        ?? agenda.track(kept, in: network.matrix)
                    choices.keep(kept, number: number, at: slot, derivedFrom: ruling)
                }
            }
            for (opened, origin, levels) in opened.reversed() {
                choices.add(opened, from: origin, derivedFrom: levels)
            }
            guard !forced.isEmpty || opened.contains(where: { !$0.choices.isEmpty }) else { return nil }
            guard network.settle(forced) else { return network.conflict }
        }
    }
}
