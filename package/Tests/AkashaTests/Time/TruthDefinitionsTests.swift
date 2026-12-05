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
    
    // MARK: - Public
    // MARK: - Private
    /// The atoms of each alternative, as text: atoms have no equality of their own.
    private func described(_ constraint: TimeConstraint) -> String {
        "\(constraint.alternatives)"
    }
}
