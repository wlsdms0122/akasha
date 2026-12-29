//
//  TruthDefinitionsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Truth nodes that stand for constraints, defined beside the reading that uses them.
@Suite("Truth Definitions Tests")
struct TruthDefinitionsTests {
    // MARK: - Property
    /// Node 1 lies at most 0, or node 2 does: two alternatives.
    private static let either = TimeConstraint(alternatives: [
        [.difference(from: 0, to: 1, most: Bound(0))],
        [.difference(from: 0, to: 2, most: Bound(0))]
    ])
    /// Node 1 and node 2 both lie after 0: one alternative.
    private static let neither = TimeConstraint([
        .difference(from: 1, to: 0, most: Bound(0, isStrict: true)),
        .difference(from: 2, to: 0, most: Bound(0, isStrict: true))
    ])
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a constraint of one alternative is given as it is, with no node")
    func givesSingleAlternative() {
        // Given
        let sut = TruthDefinitions(table: PointTable())
        
        // When
        let read = sut.truth(of: Self.neither)
        
        // Then
        #expect(described(read) == described(Self.neither))
        #expect(sut.constraints.isEmpty)
    }
    
    @Test("a constraint of several alternatives is one atom of a node that stands for it")
    func definesNode() {
        // Given
        let table = PointTable()
        let sut = TruthDefinitions(table: table)
        
        // When
        let read = sut.truth(of: Self.either)
        
        // Then
        let node = table.count - 1
        #expect(described(read) == described(ChoiceTable.truth(of: node, isNegated: false)))
        #expect(sut.constraints.map(described) == [
            described(ChoiceTable.truth(of: node, isNegated: true).or(Self.either))
        ])
    }
    
    @Test("a node that stands for others is true only with each of them, or negated with each false, and is defined")
    func definesNodeByOthers() {
        // Given
        let table = PointTable()
        let values = [table.makeNode(), table.makeNode()]
        let sut = TruthDefinitions(table: table)
        
        // When
        let both = sut.truth(of: values, isNegated: false)
        let neither = sut.truth(of: values, isNegated: true)
        let last = sut.truth(of: [values[1]], isNegated: true)
        
        // Then
        func outcome(_ read: [TimeConstraint]) -> SearchOutcome {
            TimeNetwork(nodeCount: table.count, constraints: sut.constraints + read).outcome
        }
        #expect([[both], [neither], [neither, last]].map(outcome) == [.found, .found, .found])
        #expect([[both, neither], [both, last]].map(outcome) == [.empty, .empty])
        #expect(sut.constraints.map(\.defined.count) == [3, 3, 2])
    }
    
    @Test("a named node is made once, and a reading that comes back to it reads the node")
    func namesNode() {
        // Given
        let sut = TruthDefinitions(table: PointTable())
        var inner: TimeConstraint?
        
        // When
        let read = sut.truth(named: ["pl_harbor", "pl_ship", "holding"]) {
            inner = sut.truth(named: ["pl_harbor", "pl_ship", "holding"]) { .never }
            return Self.either
        }
        let again = sut.truth(named: ["pl_harbor", "pl_ship", "holding"]) { .never }
        
        // Then
        #expect(inner.map(described) == described(read))
        #expect(described(again) == described(read))
        #expect(sut.constraints.count == 1)
    }
    
    @Test("a grounded node is read below the grounded node whose constraint reads it, and alone outside one")
    func ordersGroundedNodes() {
        // Given
        let table = PointTable()
        let sut = TruthDefinitions(table: table)
        var inner: TimeConstraint?
        var back: TimeConstraint?
        
        // When
        let read = sut.truth(named: ["pl_harbor", "pl_chest"], isGrounded: true) {
            inner = sut.truth(named: ["pl_harbor", "pl_ship"], isGrounded: true) {
                back = sut.truth(named: ["pl_harbor", "pl_chest"], isGrounded: true) { .never }
                return Self.either
            }
            return Self.either
        }
        
        // Then
        let (chest, ship) = (table.count - 2, table.count - 1)
        func below(_ node: Int, _ other: Int) -> TimeConstraint {
            ChoiceTable.truth(of: node, isNegated: false)
                .and(TimeConstraint([.difference(from: other, to: node, most: Bound(0, isStrict: true))]))
        }
        #expect(described(read) == described(ChoiceTable.truth(of: chest, isNegated: false)))
        #expect(inner.map(described) == described(below(ship, chest)))
        #expect(back.map(described) == described(below(chest, ship)))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The formula, as text: atoms have no equality of their own.
    private func described(_ constraint: TimeConstraint) -> String {
        "\(constraint.formula)"
    }
}
