//
//  DefinitionSweepTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which definitions a sweep leaves out, and that a network that leaves them out has the placements of one that holds
/// them, also once a constraint added reads one.
@Suite("Definition Sweep Tests")
struct DefinitionSweepTests {
    /// Constraints over nodes 1 and 2 from 0 to 4, truth nodes 3 to 6 and ranks 7 and 8, and one more to add.
    private struct System {
        let constraints: [TimeConstraint]
        let added: TimeConstraint
    }
    
    // MARK: - Property
    /// Node 3 stands for node 4, and node 4 for node 1 lying at 2 or later.
    private static let chain = [
        definition(of: 3, by: truth(4)),
        definition(of: 4, by: .atom(.difference(from: 1, to: 0, most: Bound(-2))))
    ]
    
    /// The rank node 8 is ordered below, where node 7 is below node 8, and whether both orders are left out.
    private static let orders = [(last: 9, isLeftOut: true), (last: 7, isLeftOut: false)]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a definition no constraint reads is left out, and with it those it alone reads")
    func leavesOutUnread() {
        // Given
        let other = TimeConstraint([.difference(from: 0, to: 1, most: Bound(4))])
        
        // When
        let sut = Self.sweep(Self.chain + [other])
        
        // Then
        #expect(sut.kept == [other])
        #expect(sut.leftOut.flatMap(\.nodes) == [3, 4])
        #expect(sut.leftOut.flatMap(\.constraints) == Self.chain)
    }
    
    @Test("a definition a constraint kept reads is kept, and with it those it reads")
    func keepsRead() {
        // Given
        let constraints = Self.chain + [TimeConstraint(formula: Self.truth(3))]
        
        // When
        let sut = Self.sweep(constraints)
        
        // Then
        #expect(sut.kept == constraints)
        #expect(sut.leftOut.isEmpty)
    }
    
    @Test("a definition of a node read elsewhere is kept")
    func keepsHeld() {
        // Given
        let constraints = Self.chain
        
        // When
        let sut = DefinitionSweep(constraints, defining: [3, 4]) { $0 == 4 }
        
        // Then
        #expect(sut.kept == [constraints[1]])
        #expect(sut.leftOut.flatMap(\.nodes) == [3])
    }
    
    @Test("definitions whose first children hold together are left out, those of a ring kept", arguments: Self.orders)
    func keepsRing(last: Int, isLeftOut: Bool) {
        // Given
        let orders = [(7, 8), (8, last)].map { Self.order($0.0, before: $0.1) }
        
        // When
        let sut = Self.sweep(orders)
        
        // Then
        #expect(sut.kept == (isLeftOut ? [] : orders))
        #expect(sut.leftOut.map(\.constraints) == (isLeftOut ? [orders] : []))
    }
    
    @Test("a constraint on instant 0 alone is kept, so one nothing meets leaves no placement")
    func keepsGround() {
        // Given
        let constraints = Self.chain + [TimeConstraint([.difference(from: 0, to: 0, most: Bound(-1))])]
        
        // When
        let sut = Self.sweep(constraints)
        
        // Then
        #expect(sut.kept == [constraints[2]])
        #expect(TimeNetwork(nodeCount: 5, constraints: constraints).outcome == .empty)
    }
    
    @Test("a network has the placements of one that holds every definition, also once a constraint added reads one")
    func keepsPlacements() {
        // Given
        var generator = SeededGenerator(seed: 77)
        let systems = (0..<3_000).map { _ in Self.system(using: &generator) }
        
        // When
        var misread: [String] = []
        var counts = [0, 0]
        for (index, system) in systems.enumerated() {
            let sut = TimeNetwork(nodeCount: 9, constraints: system.constraints)
            let networks = [
                (sut: sut, constraints: system.constraints),
                (sut: sut.adding([system.added]), constraints: system.constraints + [system.added])
            ]
            for (step, network) in networks.enumerated() {
                let isLeft = (0...4).contains { first in
                    (0...4).contains { Self.isMet(network.constraints, at: [first, $0]) }
                }
                counts[step] += isLeft ? 1 : 0
                if network.sut.outcome != (isLeft ? .found : .empty) {
                    misread.append("system \(index), step \(step): \(network.sut.outcome)")
                }
            }
            let isLeft = networks[1].sut.outcome == .found
            if sut.outcome(adding: [system.added], by: sut.projections) != (isLeft ? .found : .empty) {
                misread.append("system \(index), projected")
            }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(counts[1] > 300 && counts[1] < counts[0] && counts[0] < 2_700, "\(counts) of 3000 with a placement")
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func sweep(_ constraints: [TimeConstraint]) -> DefinitionSweep {
        DefinitionSweep(constraints, defining: Set(constraints.flatMap(\.defined))) { _ in false }
    }
    
    /// That the truth node is true.
    private static func truth(_ node: Int) -> TimeFormula {
        ChoiceTable.truth(of: node, isNegated: false).formula
    }
    
    /// That the truth node is false or `body` holds.
    private static func definition(of node: Int, by body: TimeFormula) -> TimeConstraint {
        let isFalse = ChoiceTable.truth(of: node, isNegated: true).formula
        
        return TimeConstraint(formula: .disjunction([isFalse, body]), defined: [node])
    }
    
    /// That the rank `first` lies below `second`, or `beside` holds.
    private static func order(
        _ first: Int,
        before second: Int,
        or beside: TimeAtom = .difference(from: 0, to: 1, most: Bound(1))
    ) -> TimeConstraint {
        let below = TimeAtom.difference(from: second, to: first, most: Bound(0, isStrict: true))
        
        return TimeConstraint(formula: .disjunction([.atom(below), .atom(beside)]), defined: [first, second])
    }
    
    /// A choice over the atoms and truth nodes, the definitions of these, and orders of the ranks both ways or one.
    private static func system(using generator: inout SeededGenerator) -> System {
        func atom() -> TimeAtom {
            let from = Int.random(in: 0...2, using: &generator)
            let to = (from + Int.random(in: 1...2, using: &generator)) % 3
            
            return .difference(from: from, to: to, most: Bound(BigInteger(Int.random(in: -3...2, using: &generator))))
        }
        func child(reading nodes: ClosedRange<Int>) -> TimeFormula {
            let isRead = Bool.random(using: &generator)
            
            return .all([.atom(atom())] + (isRead ? [truth(Int.random(in: nodes, using: &generator))] : []))
        }
        let within = TimeConstraint([1, 2].flatMap { node in
            [.difference(from: node, to: 0, most: Bound(0)), .difference(from: 0, to: node, most: Bound(4))]
        })
        let choice = TimeConstraint(formula: .disjunction([child(reading: 3...6), child(reading: 3...6)]))
        let truths = (3...6).map { definition(of: $0, by: child(reading: 3...6)) }
        let orders = [order(7, before: 8, or: atom())]
            + (Bool.random(using: &generator) ? [order(8, before: 7, or: atom())] : [])
        let added = Int.random(in: 0..<4, using: &generator) == 0
            ? order(8, before: 7, or: atom())
            : TimeConstraint(formula: .all([.atom(atom()), truth(Int.random(in: 3...6, using: &generator))]))
        
        return System(constraints: [within, choice] + truths + orders, added: added)
    }
    
    /// Whether nodes 1 and 2 at `places` meet the constraints with some values of the truth nodes and the ranks.
    private static func isMet(_ constraints: [TimeConstraint], at places: [Int]) -> Bool {
        (0..<16).contains { mask in
            let truths = (0..<4).map { mask >> $0 & 1 }
            
            return [[0, 0], [0, 1], [1, 0]].contains { ranks in
                let values = [0] + places + truths + ranks
                
                return constraints.allSatisfy { meets($0.formula, at: values) }
            }
        }
    }
    
    private static func meets(_ formula: TimeFormula, at values: [Int]) -> Bool {
        switch formula {
        case let .atom(.difference(from, to, most)):
            let difference = BigInteger(values[to] - values[from])
            
            return difference < most.value || difference == most.value && !most.isStrict
            
        case .atom:
            return false
            
        case let .conjunction(children):
            return children.allSatisfy { meets($0, at: values) }
            
        case let .disjunction(children):
            return children.contains { meets($0, at: values) }
        }
    }
}
