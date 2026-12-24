//
//  LinearRelaxation.swift
//  Akasha
//

/// A settled network's links over its bounds projected onto node 0, the nodes the links read and the nodes asked for,
/// as a general simplex with a variable for each of those nodes, node 0's being variable 0: each bound of the
/// sub-matrix bounds a variable or the difference of two, and each link a term of four. Closed bounds project to their
/// sub-matrix, so each of its real placements on those nodes extends to every node; its alignments, steps and lattices
/// dropped, it holds every placement.
struct LinearRelaxation {
    // MARK: - Property
    /// The simplex variable of each node read, node 0's being variable 0.
    private let variables: [Int: Int]
    /// The bounds and links over those variables.
    private var simplex: GeneralSimplex
    
    // MARK: - Initializer
    /// The relaxation of the network on node 0, the nodes its links read and `nodes`.
    init(of network: SettledNetwork, reading nodes: [Int]) {
        let links = network.links
        var read = [0]
        var variables = [0: 0]
        for node in links.flatMap({ [$0.from, $0.to, $0.baseFrom, $0.baseTo] }) + nodes where variables[node] == nil {
            variables[node] = read.count
            read.append(node)
        }
        
        let matrix = network.matrix
        var simplex = GeneralSimplex(variableCount: read.count)
        for (variable, node) in read.enumerated().dropFirst() {
            Self.assert(&simplex, variable, most: matrix.most(from: 0, to: node), back: matrix.most(from: node, to: 0))
        }
        for (first, from) in read.enumerated().dropFirst() {
            for (second, to) in read.enumerated().dropFirst(first + 1) {
                // A bound the two nodes' bounds from node 0 already give is left to them.
                let most = Self.unimplied(matrix.most(from: from, to: to), through: matrix, from: from, to: to)
                let back = Self.unimplied(matrix.most(from: to, to: from), through: matrix, from: to, to: from)
                guard most != nil || back != nil else { continue }
                
                let row = simplex.variable(of: .difference(from: first, to: second))
                Self.assert(&simplex, row, most: most, back: back)
            }
        }
        for link in links {
            let row = simplex.variable(of: Self.term(of: link, over: variables))
            Self.assert(&simplex, row, most: link.range.most, back: nil)
            if let least = link.range.least {
                simplex.assertLower(row, atLeast: Rational(least.value), isStrict: least.isStrict, identifier: row)
            }
        }
        
        self.variables = variables
        self.simplex = simplex
    }
    
    // MARK: - Public
    /// Whether some real placement meets it.
    mutating func isFeasible() -> Bool {
        simplex.check() == .feasible
    }
    
    /// A real placement meeting it, as the instant of each node it reads; `nil` where it has none.
    mutating func model() -> [Int: Rational]? {
        guard let values = simplex.model() else { return nil }
        
        return variables.mapValues { values[$0] }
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
        let term = LinearTerm.difference(from: variables[from] ?? 0, to: variables[to] ?? 0)
        let least: DeltaRational?
        switch simplex.minimum(of: term) {
        case let .bounded(optimum):
            least = optimum
            
        case .unbounded:
            least = nil
            
        case .infeasible:
            return nil
        }
        let most: DeltaRational?
        switch simplex.maximum(of: term) {
        case let .bounded(optimum):
            most = optimum
            
        case .unbounded:
            most = nil
            
        case .infeasible:
            return nil
        }
        
        return RealRange(least: least, most: most)
    }
    
    // MARK: - Private
    /// The link's `(to - from) - (baseTo - baseFrom)` over the variable of each node, node 0's and any not in
    /// `variables` being variable 0.
    private static func term(of link: DifferenceLink, over variables: [Int: Int]) -> LinearTerm {
        LinearTerm([
            (variable: variables[link.to] ?? 0, coefficient: 1),
            (variable: variables[link.from] ?? 0, coefficient: -1),
            (variable: variables[link.baseTo] ?? 0, coefficient: -1),
            (variable: variables[link.baseFrom] ?? 0, coefficient: 1)
        ])
    }
    
    /// Asserts the variable at most `most`, and its negation at most `back`.
    private static func assert(_ simplex: inout GeneralSimplex, _ variable: Int, most: Bound?, back: Bound?) {
        if let most {
            simplex.assertUpper(variable, atMost: Rational(most.value), isStrict: most.isStrict, identifier: variable)
        }
        if let back {
            simplex.assertLower(variable, atLeast: -Rational(back.value), isStrict: back.isStrict, identifier: variable)
        }
    }
    
    /// The bound on how far `to` lies after `from`; `nil` where none is, or the path through node 0 bounds it as
    /// tightly.
    private static func unimplied(_ bound: Bound?, through matrix: DistanceMatrix, from: Int, to: Int) -> Bound? {
        guard
            let bound,
            let head = matrix.most(from: from, to: 0),
            let tail = matrix.most(from: 0, to: to)
        else {
            return bound
        }
        
        return bound.isTighter(than: head.adding(tail)) ? bound : nil
    }
}
