//
//  TimeNetwork.swift
//  Akasha
//

/// The placements a set of time constraints allows. Their differences form a simple temporal network; each alignment
/// rounds a node's bounds from its calendar's start to the starts it may lie on, each step carries bounds from one
/// granule's start to the other's both ways, and two nodes on one lattice of starts lie a whole number of its steps
/// apart, and a link bounds each of its distances by the other's. Each tightens the network, and they are repeated
/// until nothing changes. A constraint of more than one alternative is searched: each placement of the network is
/// found under one choice of alternative for each.
///
/// The search settles each choice onto the network its parent settled. Before it branches, it drops the alternatives
/// whose difference or link the bounds already rule out, settles each choice left with one alternative, and gives up
/// the branch where a choice is left with none; it then branches on a choice with the fewest alternatives left. Every
/// tightening holds in every placement, so no dropped alternative or branch given up holds a placement.
///
/// A search for solutions branches on a definition (`TimeConstraint.defined`) only where the bounds make its
/// node true, and settles the others with their nodes false where no other choice is left. Every other constraint reads
/// such a node true or not at all, so a placement with it true is one with it false on every other node: the networks
/// under a definition's other alternatives lie within the one with its node false. Solutions that bound every node
/// but the defined ones alike are listed once.
///
/// The differences alone are decided exactly. The rest is sound, as every tightening holds in every placement, but not
/// complete: rounding bounds may leave bounds no placement on the starts reaches, where granules differ in length or
/// a constraint ties two calendars or a filter's granules, and a link's bounds are those of its distances taken one
/// at a time, so two links over one pair of free distances may leave bounds no placement meets at once. A search is
/// also cut after `visitLimit` branches. Its outcome tells a placement found, none left and a cut apart, so a cut
/// search never finds that no placement is left where one may be. A network the search settles proves a placement
/// only where one built within its bounds meets every constraint.
struct TimeNetwork {
    // MARK: - Property
    /// Placements past which the search stops looking for more.
    private static let solutionLimit = 64
    /// Branches a search visits before it stops.
    static let visitLimit = 200_000
    
    let nodeCount: Int
    private let visitLimit: Int
    /// The network settled under the constraints of one alternative but those `added` holds; `nil` where they leave no
    /// placement.
    private let base: SettledNetwork?
    /// The nodes past `base`'s and the atoms of one alternative that added constraints bring, settled onto a grown copy
    /// of `base` where the network is searched, so that the search owns the bounds it settles branches onto.
    private let added: (nodes: Int, atoms: [TimeAtom])
    /// The atoms of each constraint of one alternative.
    private let fixed: [TimeAtom]
    /// Each constraint of more than one alternative.
    private let choices: [SearchChoice]
    /// The truth nodes the constraints define.
    private let defined: [Int]
    
    /// Whether a placement is found, none is left, the search is cut before either, or the network it settles leaves
    /// no placement found.
    var outcome: SearchOutcome {
        let (found, isComplete) = searched(limit: 1, isWitness: true)
        
        return outcome(of: found, isComplete: isComplete)
    }
    
    /// Whether a placement may be left: a search cut at `visitLimit`, or a network settled, counts as leaving one.
    var hasHistory: Bool {
        let (found, isComplete) = searched(limit: 1, isWitness: true)
        
        return !isComplete || !found.isEmpty
    }
    
    /// The network settled under the constraints of one alternative; `nil` where they leave no placement.
    private var root: SettledNetwork? {
        guard var root = base?.grown(by: added.nodes) else { return nil }
        
        return root.settle(added.atoms) ? root : nil
    }
    
    // MARK: - Initializer
    init(nodeCount: Int, constraints: [TimeConstraint], visitLimit: Int = TimeNetwork.visitLimit) {
        let fixed = constraints.filter { $0.alternatives.count == 1 }.flatMap { $0.alternatives[0] }
        self.init(
            nodeCount: nodeCount,
            base: SettledNetwork(count: nodeCount).settled(fixed),
            added: (nodes: 0, atoms: []),
            fixed: fixed,
            choices: constraints.filter { $0.alternatives.count != 1 }.map(SearchChoice.init),
            defined: constraints.compactMap(\.defined),
            visitLimit: visitLimit
        )
    }
    
    private init(
        nodeCount: Int,
        base: SettledNetwork?,
        added: (nodes: Int, atoms: [TimeAtom]),
        fixed: [TimeAtom],
        choices: [SearchChoice],
        defined: [Int],
        visitLimit: Int
    ) {
        self.nodeCount = nodeCount
        self.base = base
        self.added = added
        self.fixed = fixed
        self.choices = choices
        self.defined = defined
        self.visitLimit = visitLimit
    }
    
    // MARK: - Public
    /// The network under each choice of alternatives that leaves a placement. A search that finds more than `limit` of
    /// them, or is cut, leaves choices unvisited whose placements may lie outside every one found, so the network
    /// without the choices, which holds in every placement, then stands for them all.
    func solutions(limit: Int = TimeNetwork.solutionLimit) -> [DistanceMatrix] {
        let (found, isComplete) = searched(limit: limit, isWitness: false)
        
        return solutions(of: found, isComplete: isComplete)
    }
    
    /// The solutions, and the outcome of the search for them.
    func searched(limit: Int = TimeNetwork.solutionLimit) -> (solutions: [DistanceMatrix], outcome: SearchOutcome) {
        let (found, isComplete) = searched(limit: limit, isWitness: false)
        let outcome = outcome(of: found, isComplete: isComplete)
        
        return (solutions: solutions(of: found, isComplete: isComplete), outcome: outcome)
    }
    
    /// Every solution, each the network under one choice of alternatives that leaves a placement, whose placements
    /// together are exactly the network's on every node but the defined truth nodes, where it holds differences alone;
    /// `nil` where the search finds more than `limit` of them or is cut, as it then leaves choices unvisited.
    func exhaustiveSolutions(limit: Int = TimeNetwork.solutionLimit) -> [DistanceMatrix]? {
        let (found, isComplete) = searched(limit: limit, isWitness: false)
        
        return isComplete ? found.map(\.matrix) : nil
    }
    
    /// The outcome of a search for a placement, and where it is `.found`, a placement that meets every constraint. Each
    /// network the search settles is tried as it is and with the nodes its links read held first, and in each a
    /// placement read finely and one read in whole granules; the first that lies on whole instants is given, or else
    /// the first that meets every constraint.
    func witness() -> (outcome: SearchOutcome, placement: Placement?) {
        let (found, isComplete) = searched(limit: 1, isWitness: true)
        guard !found.isEmpty else { return (outcome: isComplete ? .empty : .cut, placement: nil) }
        
        var first: Placement?
        for network in found {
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
    
    /// The network with the constraints added, settled onto this one. Nodes from `nodeCount` on are read by the added
    /// constraints alone, so each is numbered after this network's nodes in the order they are first read, and a node
    /// none of them reads is left out, as it is free in every placement. Where this network leaves a placement, a
    /// branch that leaves none fails on the added constraints, so the search branches on their choices first.
    func adding(_ constraints: [TimeConstraint]) -> TimeNetwork {
        let numbers = numbers(of: constraints)
        let added = numbers.isEmpty ? constraints : constraints.map { $0.renumbered(numbers) }
        let fixed = added.filter { $0.alternatives.count == 1 }.flatMap { $0.alternatives[0] }
        
        return TimeNetwork(
            nodeCount: nodeCount + numbers.count,
            base: root,
            added: (nodes: numbers.count, atoms: fixed),
            fixed: fixed + self.fixed,
            choices: added.filter { $0.alternatives.count != 1 }.map(SearchChoice.init) + choices,
            defined: added.compactMap(\.defined) + defined,
            visitLimit: visitLimit
        )
    }
    
    /// The number `adding(_:)` gives each node from `nodeCount` on that the constraints read: the next after this
    /// network's nodes, in the order they are first read.
    func numbers(of constraints: [TimeConstraint]) -> [Int: Int] {
        var numbers: [Int: Int] = [:]
        for node in constraints.flatMap(\.nodes) where node >= nodeCount && numbers[node] == nil {
            numbers[node] = nodeCount + numbers.count
        }
        
        return numbers
    }
    
    // MARK: - Private
    /// The networks the search settles, and whether it visits every choice. With `isWitness`, the search stops at the
    /// first, and a choice one of whose alternatives the bounds already meet is not branched on: a placement under any
    /// of its alternatives is one under that alternative too, as tightening by it changes nothing. The networks found
    /// then only witness that a placement may be left.
    private func searched(limit: Int, isWitness: Bool) -> (found: [SettledNetwork], isComplete: Bool) {
        guard var network = root else { return (found: [], isComplete: true) }
        
        network.record()
        var found: [SettledNetwork] = []
        var visits = 0
        let defined = Set(defined)
        let isComplete = search(
            &network,
            choices: choices,
            compared: defined.isEmpty ? nil : (0..<network.matrix.count).filter { !defined.contains($0) },
            limit: limit,
            isWitness: isWitness,
            found: &found,
            visits: &visits
        )
        
        return (found: found, isComplete: isComplete)
    }
    
    /// A search that visits every choice and settles no network leaves no placement, and one that stops before and has
    /// settled none was cut at `visitLimit`. A placement is found where one built within a network settled meets every
    /// constraint.
    private func outcome(of found: [SettledNetwork], isComplete: Bool) -> SearchOutcome {
        guard !found.isEmpty else { return isComplete ? .empty : .cut }
        
        return found.contains(where: isPlaced) ? .found : .unconfirmed
    }
    
    /// A search that stops before visiting every choice leaves choices unvisited, so the root stands for them all.
    private func solutions(of found: [SettledNetwork], isComplete: Bool) -> [DistanceMatrix] {
        guard isComplete else { return root.map { [$0.matrix] } ?? [] }
        
        return found.map(\.matrix)
    }
    
    /// Whether a placement built within the network, or within it with the nodes its links read held first, read finely
    /// or in whole granules, meets every constraint, as `witness()` tries them. A fine placement may leave a node no
    /// bound holds below between two instants, where a link to nodes on whole instants fails, and holding linked nodes
    /// one after another may leave one no whole instant.
    private func isPlaced(_ network: SettledNetwork) -> Bool {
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
        placement.meets(fixed) && choices.allSatisfy { $0.alternatives.contains(where: placement.meets) }
    }
    
    /// Whether every choice below was visited: `false` where a placement past `limit` is found, the visits run out, or,
    /// with `isWitness`, a placement is found. Each branch is settled onto `network` in place and undone before the
    /// next; the network is left changed where the search returns, for its caller to undo. Without `isWitness`, the
    /// definitions whose nodes may be false are settled with them false where nothing else is left, and branched on
    /// where that leaves no placement.
    private func search(
        _ network: inout SettledNetwork,
        choices: [SearchChoice],
        compared: [Int]?,
        limit: Int,
        isWitness: Bool,
        found: inout [SettledNetwork],
        visits: inout Int
    ) -> Bool {
        guard visits < visitLimit else { return false }
        
        visits += 1
        var open = choices
        guard propagate(&network, choices: &open, isWitness: isWitness) else { return true }
        let branching = open.indices.lazy.filter { isWitness || !open[$0].isDefinition }
        guard let index = branching.min(by: { open[$0].alternatives.count < open[$1].alternatives.count }) else {
            if !open.isEmpty {
                let mark = network.mark
                guard network.settle(open.flatMap { $0.alternatives[0] }) else {
                    network.undo(to: mark)
                    
                    return search(
                        &network,
                        choices: open.map { $0.branched() },
                        compared: compared,
                        limit: limit,
                        isWitness: isWitness,
                        found: &found,
                        visits: &visits
                    )
                }
            }
            if let compared, found.contains(where: { $0.matrix.isBounding(compared, as: network.matrix) }) {
                return true
            }
            guard found.count < limit else { return false }
            
            found.append(network.unrecorded)
            
            return !isWitness
        }
        
        var rest = open
        rest.remove(at: index)
        // An alternative that holds `.unknown` places no proof, so the exact ones are tried first.
        let exact = open[index].alternatives.filter { !$0.contains(where: \.isUnknown) }
        let loose = open[index].alternatives.filter { $0.contains(where: \.isUnknown) }
        for alternative in exact + loose {
            let mark = network.mark
            if network.settle(alternative) {
                let isVisited = search(
                    &network,
                    choices: rest,
                    compared: compared,
                    limit: limit,
                    isWitness: isWitness,
                    found: &found,
                    visits: &visits
                )
                guard isVisited else { return false }
            }
            network.undo(to: mark)
        }
        
        return true
    }
    
    /// Drops the alternatives the bounds rule out, and settles each choice left with one alternative onto the network,
    /// until none is; with `isWitness`, also drops each choice one of whose alternatives the bounds meet. `false` where
    /// a choice is left with no alternative or settling leaves no placement, with the network then part settled.
    private func propagate(
        _ network: inout SettledNetwork,
        choices: inout [SearchChoice],
        isWitness: Bool
    ) -> Bool {
        while true {
            var open: [SearchChoice] = []
            var forced: [TimeAtom] = []
            for choice in choices {
                if isWitness, choice.alternatives.contains(where: { isMet($0, in: network.matrix) }) {
                    continue
                }
                
                // A choice whose every alternative is allowed is kept as it is, as most are.
                let kept = choice.alternatives.allSatisfy { isAllowed($0, in: network.matrix) }
                    ? choice
                    : choice.filter { isAllowed($0, in: network.matrix) }
                let left = kept.alternatives
                switch left.count {
                case 0:
                    return false
                    
                case 1:
                    forced += left[0]
                    
                default:
                    open.append(kept)
                }
            }
            choices = open
            guard !forced.isEmpty else { return true }
            guard network.settle(forced) else { return false }
        }
    }
    
    /// Whether no atom of the alternative is ruled out by the bounds on its own: a difference that closes a cycle no
    /// placement meets, a link whose narrowing does, or a number past `Int`'s range. Alignments and steps are left to
    /// settling, and a condition the atoms cannot state is taken as met.
    private func isAllowed(_ alternative: [TimeAtom], in matrix: DistanceMatrix) -> Bool {
        alternative.allSatisfy { atom in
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
    }
    
    /// Whether the bounds already meet every atom of the alternative: each a difference they hold.
    private func isMet(_ alternative: [TimeAtom], in matrix: DistanceMatrix) -> Bool {
        alternative.allSatisfy { atom in
            guard case let .difference(from, to, most) = atom else { return false }
            
            return matrix.entails(from: from, to: to, most)
        }
    }
}
