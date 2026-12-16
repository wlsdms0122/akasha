//
//  ComponentNetwork.swift
//  Akasha
//

/// The placements the time constraints of one component of a `TimeNetwork` allow, its nodes numbered within it and
/// node 0 being 0: a simple temporal network, tightened until nothing changes and searched over the disjunctions of the
/// rest one child at a time. Each tightening holds in every placement, but only differences are decided exactly, so the
/// bounds may admit no placement. A definition's nodes stand for no choice of a history, so a search for solutions
/// branches on it only where the bounds rule out its first child.
struct ComponentNetwork {
    // MARK: - Property
    let nodeCount: Int
    /// The atoms outside every disjunction.
    let fixed: [TimeAtom]
    /// Each disjunction outside every other.
    let choices: [SearchChoice]
    /// The nodes the constraints define (`TimeConstraint.defined`).
    let defined: [Int]
    
    /// The network settled under the atoms outside every disjunction but those `added` holds; `nil` where they leave no
    /// placement.
    private let base: SettledNetwork?
    /// The nodes past `base`'s and the atoms outside every disjunction that added constraints bring, settled onto a
    /// grown copy of `base` where the network is searched, so that the search owns the bounds it settles branches onto.
    private let added: (nodes: Int, atoms: [TimeAtom])
    /// Whether every atom of the constraints is a difference.
    private let holdsDifferences: Bool
    private let memo = SearchMemo()
    
    /// Whether a placement is found, none is left, the search stops before either, or the network it settles leaves
    /// no placement found.
    var outcome: SearchOutcome {
        let (found, stop) = searched(isWitness: true)
        
        return memo.outcome(under: ResourceLimits.current) { outcome(of: found, isComplete: stop == nil) }
    }
    
    /// Whether a placement may be left: a search stopped at the `visits` limit, or a network settled, counts as leaving
    /// one.
    var hasHistory: Bool {
        let (found, stop) = searched(isWitness: true)
        
        return stop != nil || !found.isEmpty
    }
    
    /// The network settled under the atoms outside every disjunction; `nil` where they leave no placement.
    var root: SettledNetwork? {
        guard var root = base?.grown(by: added.nodes) else { return nil }
        
        return root.settle(added.atoms) ? root : nil
    }
    
    // MARK: - Initializer
    init(nodeCount: Int, fixed: [TimeAtom], choices: [SearchChoice], defined: [Int]) {
        self.init(
            nodeCount: nodeCount,
            base: SettledNetwork(count: nodeCount).settled(fixed),
            added: (nodes: 0, atoms: []),
            fixed: fixed,
            choices: choices,
            defined: defined,
            holdsDifferences: Self.areDifferences(fixed, choices)
        )
    }
    
    private init(
        nodeCount: Int,
        base: SettledNetwork?,
        added: (nodes: Int, atoms: [TimeAtom]),
        fixed: [TimeAtom],
        choices: [SearchChoice],
        defined: [Int],
        holdsDifferences: Bool
    ) {
        self.nodeCount = nodeCount
        self.base = base
        self.added = added
        self.fixed = fixed
        self.choices = choices
        self.defined = defined
        self.holdsDifferences = holdsDifferences
    }
    
    // MARK: - Public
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
    
    /// The network under each choice of children that leaves a placement. A search that finds more than
    /// `solutions` of them, or stops, leaves choices unvisited whose placements may lie outside every one found, so
    /// the network without the choices, which holds in every placement, then holds them all with those found.
    func solutions() -> ComponentSolutions {
        let (found, stop) = searched(isWitness: false)
        
        return solutions(of: found, stop: stop)
    }
    
    /// The solutions, and the outcome of the search for them.
    func searched() -> (solutions: ComponentSolutions, outcome: SearchOutcome) {
        let (found, stop) = searched(isWitness: false)
        let outcome = outcome(of: found, isComplete: stop == nil)
        
        return (solutions: solutions(of: found, stop: stop), outcome: outcome)
    }
    
    /// Every solution, each the network under one choice of children that leaves a placement, whose placements
    /// together are exactly the network's on every node but the defined nodes, where it holds differences alone;
    /// `nil` where the search finds more than `solutions` of them or stops, as it then leaves choices unvisited.
    func exhaustiveSolutions() -> ComponentSolutions? {
        let (found, stop) = searched(isWitness: false)
        if let stop {
            ResourceLimits.current.record([stop])
            
            return nil
        }
        
        return ComponentSolutions(found: found.all, network: self)
    }
    
    /// How far the node `to` lies after the node `from` over every solution, each as `restriction` gives it, from
    /// `known`, a range some solutions reach, within `outer`, one no solution passes. A witness search held past a
    /// bound halfway between an end of each finds a network whose placements are all solutions, as the bounds meet
    /// every choice it leaves, and the range joins what it reaches; where none is found, `outer` is drawn in to the
    /// bound. Where a search stops, it is `outer` as drawn in so far, with the limit it stopped at.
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
        while true {
            var bounds: [Bound?] = [nil, nil]
            if let range {
                for (end, reached) in [range.most, range.least?.negated].enumerated() {
                    guard let reached, reached.isTighter(than: ceilings[end]) else { continue }
                    
                    bounds[end] = reached.halfway(to: ceilings[end])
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
            let held = searched(isWitness: true, choosing: choices)
            if let network = held.found.all.first {
                let reached = network.distance(from: from, to: to)
                range = range?.joined(with: reached) ?? reached
                
                continue
            }
            if let stop = held.stop {
                return (range: DistanceRange(least: ceilings[1]?.negated, most: ceilings[0]), stop: stop)
            }
            guard range != nil else { return (range: nil, stop: nil) }
            
            for end in bounds.indices where bounds[end] != nil {
                ceilings[end] = bounds[end]
            }
        }
    }
    
    /// The outcome of a search for a placement, and where it is `.found`, a placement that meets every constraint. Each
    /// network the search settles is tried as it is and with the nodes its links read held first, and in each a
    /// placement read finely and one read in whole granules; the first that lies on whole instants is given, or else
    /// the first that meets every constraint.
    func witness() -> (outcome: SearchOutcome, placement: Placement?) {
        let (found, stop) = searched(isWitness: true)
        guard !found.isEmpty else { return (outcome: stop == nil ? .empty : .stopped, placement: nil) }
        
        var first: Placement?
        for network in found.all {
            for isPinned in [false, true] {
                guard let built = isPinned ? network.pinningLinkedNodes() : network else { continue }
                
                for isWhole in [false, true] {
                    guard let placement = Placement(within: built, isWhole: isWhole), isMet(by: placement) else {
                        continue
                    }
                    guard !placement.isWhole else { return (outcome: .found, placement: placement) }
                    
                    first = first ?? placement
                }
            }
        }
        
        return (outcome: first == nil ? .unconfirmed : .found, placement: first)
    }
    
    /// The network with `nodes` more and the atoms, choices and definitions added, settled onto this one. Where this
    /// network leaves a placement, a branch that leaves none fails on the added constraints, so the search branches on
    /// their choices first; their definitions, whose first child reads the nodes it defines alone, after this one's.
    func adding(nodes: Int, fixed: [TimeAtom], choices: [SearchChoice], defined: [Int]) -> ComponentNetwork {
        ComponentNetwork(
            nodeCount: nodeCount + nodes,
            base: root,
            added: (nodes: nodes, atoms: fixed),
            fixed: fixed + self.fixed,
            choices: choices.filter { !$0.isDefinition } + self.choices + choices.filter(\.isDefinition),
            defined: defined + self.defined,
            holdsDifferences: holdsDifferences && Self.areDifferences(fixed, choices)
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
            fixed += other.network.fixed.map { $0.renumbered(numbers) }
            choices += other.network.choices.map { $0.renumbered(numbers) }
            defined += other.network.defined.compactMap { numbers[$0] }
        }
        
        return adding(nodes: nodes, fixed: fixed, choices: choices, defined: defined)
    }
    
    // MARK: - Private
    /// Whether every atom, and every atom of every child of the choices, is a difference.
    private static func areDifferences(_ atoms: [TimeAtom], _ choices: [SearchChoice]) -> Bool {
        let isDifference: (TimeAtom) -> Bool = { atom in
            guard case .difference = atom else { return false }
            
            return true
        }
        
        return atoms.allSatisfy(isDifference)
            && choices.allSatisfy { $0.disjuncts.allSatisfy { $0.atoms.allSatisfy(isDifference) } }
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
            searched(isWitness: isWitness, choosing: [])
        }
        if isWitness, let stop {
            ResourceLimits.current.record([stop])
        }
        
        return (found: found, stop: stop)
    }
    
    /// The search `searched(isWitness:)` runs, over the network held to `choices` too.
    private func searched(
        isWitness: Bool,
        choosing choices: [SearchChoice]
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
    /// or in whole granules, meets every constraint, as `witness()` tries them; a fine one may leave a node between two
    /// instants where a link fails, and holding linked nodes may leave one no whole instant. A network of differences
    /// alone, closed exactly, holds or entails each constraint and leaves a placement, so none is built for it.
    private func isPlaced(_ network: SettledNetwork) -> Bool {
        if holdsDifferences, network.matrix.isExact {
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
        
        return false
    }
    
    private func isMet(by placement: Placement) -> Bool {
        placement.meets(fixed) && choices.allSatisfy { $0.disjuncts.contains(where: placement.meets) }
    }
    
    /// Whether every choice below was visited: `false` where a placement past `solutions` is found, the visits run out,
    /// or, with `isWitness`, a placement is found. Branches are settled onto `network` in place and undone, held on a
    /// stack of `SearchFrame`s. Children whose every way reads `.unknown` go last. Without `isWitness`, definitions
    /// left alone are settled to their first child, and where that leaves no placement, the first in conflict is
    /// branched on.
    private func search(
        _ network: inout SettledNetwork,
        choices: [SearchChoice],
        compared: [Int]?,
        isWitness: Bool,
        found: inout FoundNetworks,
        visits: inout Int,
        stop: inout ResourceLimit?
    ) -> Bool {
        let limits = ResourceLimits.current
        // The choices branched on, the innermost last, and the choices of the visit to make next.
        var frames: [SearchFrame] = []
        var visiting: CheckedChoices? = CheckedChoices(new: choices)
        var agenda = ChoiceAgenda()
        while true {
            if let choices = visiting {
                visiting = nil
                guard visits + 1 <= limits[.visits] else {
                    stop = .visits
                    
                    return false
                }
                
                visits += 1
                var open = choices
                if propagate(&network, choices: &open, agenda: &agenda, isWitness: isWitness) {
                    let entries = open.entries
                    let branching = entries.indices.lazy.filter { isWitness || !entries[$0].choice.isDefinition }
                    let width = { (index: Int) in entries[index].choice.disjuncts.count }
                    if let index = branching.min(by: { width($0) < width($1) }) {
                        // A child that holds `.unknown` in every way places no proof, so the others are tried first.
                        let disjuncts = entries[index].choice.disjuncts
                        let ordered = disjuncts.filter { !$0.isLoose } + disjuncts.filter(\.isLoose)
                        let rest = open.removing(at: index)
                        frames.append(SearchFrame(disjuncts: ordered, rest: rest, tracked: agenda.mark))
                    } else {
                        if !entries.isEmpty {
                            let mark = network.mark
                            let choices = open.choices
                            let falsity = Self.split(.conjunction(choices.map { $0.disjuncts[0] }))
                            if !falsity.choices.isEmpty || !network.settle(falsity.atoms) {
                                network.undo(to: mark)
                                visiting = open.branching(at: Self.conflicting(choices, in: &network))
                                
                                continue
                            }
                        }
                        let isBounded = compared.map { found.contains(bounding: $0, as: network) } ?? false
                        if !isBounded {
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
            // The visit made every choice below it, or a choice is to be branched on.
            guard var frame = frames.popLast() else { return true }
            
            if let mark = frame.mark {
                network.undo(to: mark)
                agenda.undo(to: frame.tracked)
            }
            while let disjunct = frame.advance() {
                let branch = Self.split(disjunct)
                let mark = network.mark
                if network.settle(branch.atoms) {
                    frame.mark = mark
                    visiting = frame.rest.following(branch.choices)
                    frames.append(frame)
                    
                    break
                }
                network.undo(to: mark)
            }
        }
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
    /// disjunctions added as choices, until none is; also drops each definition, and with `isWitness` each choice, one
    /// of whose children the bounds meet. `false` where a choice is left with no child or settling leaves no placement,
    /// with the network then part settled. A choice checked where no cell its check reads has changed since is kept.
    private func propagate(
        _ network: inout SettledNetwork,
        choices: inout CheckedChoices,
        agenda: inout ChoiceAgenda,
        isWitness: Bool
    ) -> Bool {
        while true {
            agenda.startScan(since: choices.checked, in: network.matrix)
            var open = CheckedChoices(checked: network.matrix.mark.changed)
            var forced: [TimeAtom] = []
            var opened: [SearchChoice] = []
            for (choice, number) in choices.entries {
                // Each check reads cells of the bounds alone, so where none has changed, it would keep it as it is.
                if let number, !agenda.isChanged(number) {
                    open.append(choice, number: number)
                    continue
                }
                
                let isDropped = isWitness || choice.isDefinition
                if isDropped, choice.disjuncts.contains(where: { Self.isMet($0, in: network.matrix) }) {
                    continue
                }
                
                // A choice whose every child is allowed is kept as it is, as most are.
                let kept = choice.disjuncts.allSatisfy { Self.isAllowed($0, in: network.matrix) }
                    ? choice
                    : choice.filter { Self.isAllowed($0, in: network.matrix) }
                let left = kept.disjuncts
                switch left.count {
                case 0:
                    return false
                    
                case 1:
                    let branch = Self.split(left[0])
                    forced += branch.atoms
                    opened += branch.choices
                    
                default:
                    open.append(kept, number: number ?? agenda.track(kept, isDropped: isDropped, in: network.matrix))
                }
            }
            choices = open.following(opened)
            guard !forced.isEmpty || !opened.isEmpty else { return true }
            guard network.settle(forced) else { return false }
        }
    }
}
