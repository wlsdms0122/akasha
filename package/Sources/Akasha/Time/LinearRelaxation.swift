//
//  LinearRelaxation.swift
//  Akasha
//

/// A settled network's links over its bounds projected onto node 0, the nodes the links read and the nodes asked for,
/// as a general simplex with a variable for each. Closed bounds project to their sub-matrix, so each of its real
/// placements on those nodes extends to every node. The bounds between two nodes neither of which is node 0 are added
/// lazily, as the simplex's values break them: a solution of some of them that meets the rest is one of all. Read again
/// for another network of the same nodes, it starts from the tableau and the values it was left with.
struct LinearRelaxation {
    // MARK: - Property
    /// The variable of each node read so far.
    private var variables = [0: 0]
    /// The nodes read of the network it holds, node 0 left out.
    private var read: [Int] = []
    /// Each bound between the variables of two nodes read, those after one together.
    private var bounds: [(from: Int, to: Int, most: Bound, levels: DecisionLevels)] = []
    /// The variables of each two nodes that had a bound between them added so far, the lower first.
    private var pairs: [(from: Int, to: Int)] = []
    private var simplex = GeneralSimplex(variableCount: 1)
    /// By the identifier of each bound asserted, the branches it was derived from.
    private var levels: [DecisionLevels] = []
    /// Where it has no placement, the branches the bounds that leave none were derived from.
    private(set) var conflict = DecisionLevels.none
    
    /// Where the simplex last put each node read of the network it holds.
    var placement: RealPlacement {
        RealPlacement(instants: Dictionary(uniqueKeysWithValues: read.map { node in
            (key: node, value: simplex.value(of: variable(of: node)))
        }))
    }
    
    // MARK: - Initializer
    /// The relaxation of no network.
    init() {}
    
    /// The relaxation of the network on node 0, the nodes its links read and `nodes`, starting from `start`, or with
    /// each node at the earliest instant the bounds leave it, where a granule's start is most often met.
    init(
        of network: SettledNetwork,
        reading nodes: [Int],
        from start: RealPlacement = RealPlacement(instants: [:])
    ) {
        hold(network, reading: nodes, from: start)
    }
    
    // MARK: - Public
    /// Holds the network, on node 0, the nodes its links read and `nodes`, in place of the one it held. A node read for
    /// the first time is put where `start` puts it, or at the earliest instant the bounds leave it.
    mutating func hold(
        _ network: SettledNetwork,
        reading nodes: [Int],
        from start: RealPlacement = RealPlacement(instants: [:])
    ) {
        let links = network.derivedLinks
        let matrix = network.matrix
        simplex.undo(to: 0)
        levels.removeAll(keepingCapacity: true)
        var seen: Set<Int> = [0]
        read = (links.flatMap(\.link.nodes) + nodes).filter { seen.insert($0).inserted }
        for node in read where variables[node] == nil {
            let earliest = matrix.most(from: node, to: 0).map { .zero - $0.limit } ?? DeltaRational.zero
            variables[node] = simplex.addVariable(at: start.instants[node] ?? earliest)
        }
        
        bounds.removeAll(keepingCapacity: true)
        for from in read {
            for to in read where from != to {
                if let bound = bound(from: from, to: to, in: matrix) {
                    bounds.append(bound)
                }
            }
        }
        for node in read {
            let variable = variable(of: node)
            assert(variable, most: matrix.most(from: 0, to: node), derivedFrom: matrix.levels(from: 0, to: node))
            assert(variable, back: matrix.most(from: node, to: 0), derivedFrom: matrix.levels(from: node, to: 0))
        }
        for (link, levels) in links {
            let row = simplex.variable(of: term(of: link))
            assert(row, most: link.range.most, derivedFrom: levels)
            assert(row, back: link.range.least?.negated, derivedFrom: levels)
        }
        let nodes = Dictionary(uniqueKeysWithValues: read.map { (variable(of: $0), $0) })
        for (first, second) in pairs {
            guard let from = nodes[first], let to = nodes[second] else { continue }
            
            for bound in [bound(from: from, to: to, in: matrix), bound(from: to, to: from, in: matrix)] {
                bound.map { add($0) }
            }
        }
    }
    
    /// Whether some real placement meets it; `placement` is then one.
    mutating func isFeasible() -> Bool {
        while true {
            if case let .infeasible(explanation) = simplex.check() {
                conflict = explanation.reduce(.none) { $0.union(levels[$1]) }
                
                return false
            }
            guard addBrokenBounds() else { return true }
        }
    }
    
    /// A real placement meeting it, as the instant of each node it reads; `nil` where it has none.
    mutating func model() -> [Int: Rational]? {
        guard isFeasible() else { return nil }
        
        var delta = simplex.largestDelta
        for bound in bounds {
            let distance = simplex.value(of: bound.to) - simplex.value(of: bound.from)
            delta = min(delta, DeltaRational.largestDelta(below: distance, above: bound.most.limit))
        }
        
        return placement.instants.mapValues { $0.value(at: delta) }
    }
    
    /// Whether each of its real placements, of which it has one, meets the link, whose nodes are among those it reads.
    mutating func entails(_ link: DifferenceLink) -> Bool {
        guard isFeasible() else { return false }
        
        let term = term(of: link)
        if let most = link.range.most {
            guard let optimum = optimum({ $0.maximum(of: term) }), optimum <= most.limit else { return false }
        }
        if let back = link.range.least?.negated {
            guard let optimum = optimum({ $0.minimum(of: term) }), .zero - optimum <= back.limit else { return false }
        }
        
        return true
    }
    
    /// How far `to` lies after `from` over its real placements, each end the integer bound of its optimum
    /// (`DeltaRational.lowerIntegerBound`, `upperIntegerBound`); `nil` where it has no placement. Both nodes are among
    /// those it reads.
    mutating func distance(from: Int, to: Int) -> DistanceRange? {
        range(from: from, to: to).map { range in
            DistanceRange(
                least: range.least.map { Bound($0.lowerIntegerBound) },
                most: range.most.map { Bound($0.upperIntegerBound) }
            )
        }
    }
    
    /// How far `to` lies after `from` over its real placements; `nil` where it has none. Both nodes are among those it
    /// reads.
    mutating func range(from: Int, to: Int) -> RealRange? {
        guard isFeasible() else { return nil }
        
        let term = LinearTerm.difference(from: variable(of: from), to: variable(of: to))
        
        return RealRange(
            least: optimum { $0.minimum(of: term) },
            most: optimum { $0.maximum(of: term) }
        )
    }
    
    // MARK: - Private
    /// The link's `(to - from) - (baseTo - baseFrom)` over the variable of each node.
    private func term(of link: DifferenceLink) -> LinearTerm {
        LinearTerm([
            (variable: variable(of: link.to), coefficient: 1),
            (variable: variable(of: link.from), coefficient: -1),
            (variable: variable(of: link.baseTo), coefficient: -1),
            (variable: variable(of: link.baseFrom), coefficient: 1)
        ])
    }
    
    /// The variable of a node read, node 0's for any other.
    private func variable(of node: Int) -> Int {
        variables[node] ?? 0
    }
    
    /// The bound the matrix holds between the variables of two nodes; `nil` where it holds none.
    private func bound(
        from: Int,
        to: Int,
        in matrix: DistanceMatrix
    ) -> (from: Int, to: Int, most: Bound, levels: DecisionLevels)? {
        matrix.most(from: from, to: to).map { most in
            (from: variable(of: from), to: variable(of: to), most: most, levels: matrix.levels(from: from, to: to))
        }
    }
    
    /// The optimum `read` reads, over every bound, of a relaxation that has a placement; `nil` where it is unbounded.
    /// An optimum over some of the bounds whose placement meets the rest is one over all.
    private mutating func optimum(_ read: (inout GeneralSimplex) -> SimplexOptimum) -> DeltaRational? {
        while case let .bounded(optimum) = read(&simplex) {
            guard addBrokenBounds() else { return optimum }
        }
        // Without a bound that stops it, no placement tells which one would, so each is added.
        for bound in bounds {
            add(bound)
        }
        guard case let .bounded(optimum) = read(&simplex) else { return nil }
        
        return optimum
    }
    
    /// Adds, for each variable, the bound after it that the values break by the most; `false` where they break none.
    private mutating func addBrokenBounds() -> Bool {
        var broken: [(from: Int, to: Int, most: Bound, levels: DecisionLevels)] = []
        var furthest = DeltaRational.zero
        for bound in bounds {
            let distance = simplex.value(of: bound.to) - simplex.value(of: bound.from)
            let excess = distance - bound.most.limit
            guard .zero < excess else { continue }
            
            if broken.last?.from != bound.from {
                broken.append(bound)
                furthest = excess
            } else if furthest < excess {
                broken[broken.count - 1] = bound
                furthest = excess
            }
        }
        for bound in broken {
            add(bound)
        }
        
        return !broken.isEmpty
    }
    
    /// Adds the bound to the simplex, the two between a pair of variables on one row.
    private mutating func add(_ bound: (from: Int, to: Int, most: Bound, levels: DecisionLevels)) {
        let pair = (from: min(bound.from, bound.to), to: max(bound.from, bound.to))
        let count = simplex.variableCount
        let row = simplex.variable(of: .difference(from: pair.from, to: pair.to))
        if row == count {
            pairs.append(pair)
        }
        if bound.from < bound.to {
            assert(row, most: bound.most, derivedFrom: bound.levels)
        } else {
            assert(row, back: bound.most, derivedFrom: bound.levels)
        }
    }
    
    /// Asserts the variable at most `most`, where it is bounded so.
    private mutating func assert(_ variable: Int, most: Bound?, derivedFrom levels: DecisionLevels) {
        guard let most else { return }
        
        let value = Rational(most.value)
        simplex.assertUpper(variable, atMost: value, isStrict: most.isStrict, identifier: self.levels.count)
        self.levels.append(levels)
    }
    
    /// Asserts the variable's negation at most `back`, where it is bounded so.
    private mutating func assert(_ variable: Int, back: Bound?, derivedFrom levels: DecisionLevels) {
        guard let back else { return }
        
        let value = -Rational(back.value)
        simplex.assertLower(variable, atLeast: value, isStrict: back.isStrict, identifier: self.levels.count)
        self.levels.append(levels)
    }
}
