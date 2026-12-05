//
//  TimeNetwork.swift
//  Akasha
//

// The placements a set of time constraints allows. Their differences form a simple temporal network; each alignment
// rounds a node's bounds from its calendar's start to the starts it may lie on, each step carries bounds from one
// granule's start to the other's both ways, and two nodes on one lattice of starts lie a whole number of its steps
// apart, and a link bounds each of its distances by the other's. Each tightens the network, and they are repeated
// until nothing changes. A constraint of more than one alternative is searched: each placement of the network is
// found under one choice of alternative for each.
//
// The search settles each choice onto the network its parent settled. Before it branches, it drops the alternatives
// whose difference or link the bounds already rule out, settles each choice left with one alternative, and gives up
// the branch where a choice is left with none; it then branches on a choice with the fewest alternatives left. Every
// tightening holds in every placement, so no dropped alternative or branch given up holds a placement.
//
// The differences alone are decided exactly. The rest is sound, as every tightening holds in every placement, but not
// complete: rounding bounds may leave bounds no placement on the starts reaches, where granules differ in length or
// a constraint ties two calendars or a filter's granules, and a link's bounds are those of its distances taken one
// at a time, so two links over one pair of free distances may leave bounds no placement meets at once. A search is
// also cut after `visitLimit` branches; a cut search counts as one stopped at its limit, so it never finds that no
// placement is left where one may be.
struct TimeNetwork {
    // MARK: - Property
    // Rounds of tightening before the network is taken as settled, and starts a step's bound is carried over.
    private static let roundLimit = 2_000
    private static let searchLimit = 4_096
    // Placements past which the search stops looking for more.
    private static let solutionLimit = 64
    // Branches the search visits before it stops.
    private static let visitLimit = 200_000
    
    let nodeCount: Int
    let constraints: [TimeConstraint]
    
    // Whether a placement is left. A search cut at `visitLimit` counts as leaving one.
    var hasHistory: Bool {
        !placements(limit: 1, isWitness: true).isEmpty
    }
    
    // MARK: - Initializer
    init(nodeCount: Int, constraints: [TimeConstraint]) {
        self.nodeCount = nodeCount
        self.constraints = constraints
    }
    
    // MARK: - Public
    // The network under each choice of alternatives that leaves a placement. A search that finds more than `limit` of
    // them, or is cut, leaves choices unvisited whose placements may lie outside every one found, so the network
    // without the choices, which holds in every placement, then stands for them all.
    func solutions(limit: Int = TimeNetwork.solutionLimit) -> [DistanceMatrix] {
        placements(limit: limit, isWitness: false)
    }
    
    // MARK: - Private
    // With `isWitness`, the search stops at the first placement, and a choice one of whose alternatives the bounds
    // already meet is not branched on: a placement under any of its alternatives is one under that alternative too, as
    // tightening by it changes nothing. The networks found then only witness that a placement is left.
    private func placements(limit: Int, isWitness: Bool) -> [DistanceMatrix] {
        let fixed = constraints.filter { $0.alternatives.count == 1 }.flatMap { $0.alternatives[0] }
        let choices = constraints.filter { $0.alternatives.count != 1 }.map(\.alternatives)
        guard let root = settle(fixed, onto: SettledNetwork(count: nodeCount)) else { return [] }
        
        var found: [DistanceMatrix] = []
        var visits = 0
        let isComplete = search(
            root,
            choices: choices,
            limit: limit,
            isWitness: isWitness,
            found: &found,
            visits: &visits
        )
        
        return isComplete ? found : [root.matrix]
    }
    
    // Whether every choice below was visited: `false` where a placement past `limit` is found, the visits run out, or,
    // with `isWitness`, a placement is found.
    private func search(
        _ network: SettledNetwork,
        choices: [[[TimeAtom]]],
        limit: Int,
        isWitness: Bool,
        found: inout [DistanceMatrix],
        visits: inout Int
    ) -> Bool {
        guard visits < TimeNetwork.visitLimit else { return false }
        
        visits += 1
        var network = network
        var open = choices
        guard propagate(&network, choices: &open, isWitness: isWitness) else { return true }
        guard let index = open.indices.min(by: { open[$0].count < open[$1].count }) else {
            guard found.count < limit else { return false }
            
            found.append(network.matrix)
            
            return !isWitness
        }
        
        var rest = open
        rest.remove(at: index)
        for alternative in open[index] {
            guard let child = settle(alternative, onto: network) else { continue }
            guard
                search(child, choices: rest, limit: limit, isWitness: isWitness, found: &found, visits: &visits)
            else {
                return false
            }
        }
        
        return true
    }
    
    // Drops the alternatives the bounds rule out, and settles each choice left with one alternative onto the network,
    // until none is; with `isWitness`, also drops each choice one of whose alternatives the bounds meet. `false` where
    // a choice is left with no alternative or settling leaves no placement.
    private func propagate(
        _ network: inout SettledNetwork,
        choices: inout [[[TimeAtom]]],
        isWitness: Bool
    ) -> Bool {
        while true {
            var open: [[[TimeAtom]]] = []
            var forced: [TimeAtom] = []
            for alternatives in choices {
                if isWitness, alternatives.contains(where: { isMet($0, in: network.matrix) }) {
                    continue
                }
                
                let left = alternatives.filter { isAllowed($0, in: network.matrix) }
                switch left.count {
                case 0:
                    return false
                    
                case 1:
                    forced += left[0]
                    
                default:
                    open.append(left)
                }
            }
            choices = open
            guard !forced.isEmpty else { return true }
            guard let settled = settle(forced, onto: network) else { return false }
            
            network = settled
        }
    }
    
    // Whether no atom of the alternative is ruled out by the bounds on its own: a difference that closes a cycle no
    // placement meets, a link whose narrowing does, or a number past `Int`'s range. Alignments and steps are left to
    // settling.
    private func isAllowed(_ alternative: [TimeAtom], in matrix: DistanceMatrix) -> Bool {
        alternative.allSatisfy { atom in
            switch atom {
            case let .difference(from, to, most):
                return matrix.allows(from: from, to: to, most)
                
            case let .link(link):
                return [link, link.crossed, link.reversed, link.crossed.reversed].allSatisfy { link in
                    narrowings(by: link, in: matrix).allSatisfy { matrix.allows(from: $0.from, to: $0.to, $0.most) }
                }
                
            case .alignment, .step:
                return true
                
            case .never:
                return false
            }
        }
    }
    
    // Whether the bounds already meet every atom of the alternative: each a difference they hold.
    private func isMet(_ alternative: [TimeAtom], in matrix: DistanceMatrix) -> Bool {
        alternative.allSatisfy { atom in
            guard case let .difference(from, to, most) = atom else { return false }
            
            return matrix.entails(from: from, to: to, most)
        }
    }
    
    // Settles the atoms onto the network: tightens it by their differences, then repeats the rounds of tightening by
    // every alignment, step, link and lattice it holds until nothing changes. `nil` where no placement is left.
    private func settle(_ atoms: [TimeAtom], onto network: SettledNetwork) -> SettledNetwork? {
        var network = network
        var isChanged = false
        for atom in atoms {
            switch atom {
            case let .difference(from, to, most):
                switch network.matrix.tighten(from: from, to: to, most) {
                case .emptied:
                    return nil
                    
                case .tightened:
                    isChanged = true
                    
                case .unchanged:
                    break
                }
                
            case let .alignment(node, origin, granularity):
                network.rounded.append(atom)
                if let lattice = granularity.lattice {
                    network.lattices[[origin, lattice.step, lattice.phase], default: []].append(node)
                }
                isChanged = true
                
            case .step, .link:
                network.rounded.append(atom)
                isChanged = true
                
            case .never:
                return nil
            }
        }
        // A settled network that no atom changed is settled still.
        guard isChanged else { return network }
        
        for _ in 0..<TimeNetwork.roundLimit {
            var isTightened = false
            for atom in network.rounded {
                switch tighten(&network.matrix, by: atom) {
                case .emptied:
                    return nil
                    
                case .tightened:
                    isTightened = true
                    
                case .unchanged:
                    break
                }
            }
            for (key, nodes) in network.lattices {
                switch tighten(&network.matrix, nodes: nodes, onStepsOf: key[1]) {
                case .emptied:
                    return nil
                    
                case .tightened:
                    isTightened = true
                    
                case .unchanged:
                    break
                }
            }
            guard isTightened else { break }
        }
        
        return network
    }
    
    private func tighten(_ matrix: inout DistanceMatrix, by atom: TimeAtom) -> Tightening {
        switch atom {
        case let .alignment(node, origin, granularity):
            return align(&matrix, node: node, origin: origin, to: granularity)
            
        case let .step(from, to, origin, step):
            return carry(&matrix, from: from, to: to, origin: origin, through: step)
            
        case let .link(link):
            return [link, link.crossed, link.reversed, link.crossed.reversed].reduce(.unchanged) { result, link in
                combine(result, narrow(&matrix, by: link))
            }
            
        case .difference, .never:
            return .unchanged
        }
    }
    
    // Rounds the node's bounds from `origin` to the starts it may lie on.
    private func align(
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
    
    // Carries bounds through the step: `to` lies between the images of `from`'s bounds, and `from` between the
    // first and the last start whose image lies within `to`'s.
    private func carry(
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
                for _ in 0..<TimeNetwork.searchLimit {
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
                for _ in 0..<TimeNetwork.searchLimit {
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
    
    // Bounds the link's first distance by the base distance's bounds moved by its range.
    private func narrow(_ matrix: inout DistanceMatrix, by link: DifferenceLink) -> Tightening {
        narrowings(by: link, in: matrix).reduce(.unchanged) { result, narrowing in
            combine(result, matrix.tighten(from: narrowing.from, to: narrowing.to, narrowing.most))
        }
    }
    
    // The bounds `narrow(_:by:)` tightens by, read from the base distance's bounds before either.
    private func narrowings(
        by link: DifferenceLink,
        in matrix: DistanceMatrix
    ) -> [(from: Int, to: Int, most: Bound)] {
        let base = matrix.distance(from: link.baseFrom, to: link.baseTo)
        var result: [(from: Int, to: Int, most: Bound)] = []
        if let most = base.most, let extra = link.range.most, let bound = try? most.adding(extra) {
            result.append((from: link.from, to: link.to, most: bound))
        }
        if
            let least = base.least,
            let extra = link.range.least,
            let bound = try? least.adding(extra),
            let value = try? bound.value.negated()
        {
            result.append((from: link.to, to: link.from, most: Bound(value, isStrict: bound.isStrict)))
        }
        
        return result
    }
    
    // Two nodes on one lattice lie a multiple of its step apart.
    private func tighten(_ matrix: inout DistanceMatrix, nodes: [Int], onStepsOf step: Int) -> Tightening {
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
    
    // The least `node` lies after `origin`.
    private func earliest(of node: Int, from origin: Int, in matrix: DistanceMatrix) -> Bound? {
        matrix.distance(from: origin, to: node).least
    }
    
    private func raise(_ matrix: inout DistanceMatrix, node: Int, origin: Int, to least: Int) -> Tightening {
        guard least != Int.min else { return .unchanged }
        
        return matrix.tighten(from: node, to: origin, Bound(-least))
    }
    
    private func combine(_ first: Tightening, _ second: Tightening) -> Tightening {
        if first == .emptied || second == .emptied {
            return .emptied
        }
        
        return first == .tightened || second == .tightened ? .tightened : .unchanged
    }
}
