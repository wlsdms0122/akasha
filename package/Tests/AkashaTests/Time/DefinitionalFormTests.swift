//
//  DefinitionalFormTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// A constraint with the definitions held beside it, which stay at the top where readings combine under a connective.
@Suite("Definitional Form Tests")
struct DefinitionalFormTests {
    // MARK: - Property
    /// Node 0 lies at most 5 after node 1, and not before it.
    private static let real = TimeConstraint([
        .difference(from: 1, to: 0, most: Bound(5)),
        .difference(from: 0, to: 1, most: Bound(0))
    ])
    /// Node 0 lies at most 3 after node 1.
    private static let near = TimeConstraint([.difference(from: 1, to: 0, most: Bound(3))])
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a conjunction holds the constraints that define nodes beside the conjunction of the others")
    func splitsConjunction() {
        // Given
        let definition = Self.below(2, 3)
        
        // When
        let sut = DefinitionalForm(conjunction: [Self.real, definition, Self.near])
        
        // Then
        #expect(described(sut.constraint) == described(TimeConstraint.always.and(Self.real).and(Self.near)))
        #expect(sut.definitions.map(\.defined) == [[2, 3]])
        #expect(sut.constraints.map(\.defined) == [[], [2, 3]])
    }
    
    @Test("a disjunction of two readings joins their constraints and keeps both definitions at the top")
    func keepsDefinitionsOutOfDisjunction() {
        // Given
        let first = DefinitionalForm(conjunction: [Self.real, Self.below(2, 3)])
        let second = DefinitionalForm(conjunction: [Self.near, Self.below(3, 2)])
        
        // When
        let sut = first.or(second)
        
        // Then
        #expect(described(sut.constraint) == described(first.constraint.or(second.constraint)))
        #expect(sut.constraints.map(\.defined) == [[], [2, 3], [3, 2]])
    }
    
    @Test("definitions kept at the top are read as definitions: placements that differ only in ranks are listed once")
    func readsKeptDefinitions() throws {
        // Given
        let first = DefinitionalForm(conjunction: [Self.real, Self.below(2, 3)])
        let second = DefinitionalForm(conjunction: [Self.real, Self.below(3, 2)])
        let sut = TimeNetwork(nodeCount: 4, constraints: first.or(second).constraints)
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1]))
        
        // Then
        #expect(solutions.count == 1)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// That the rank `rank` lies below `outer`, or that node 1 lies at or before node 0: a definition of the two ranks.
    private static func below(_ rank: Int, _ outer: Int) -> TimeConstraint {
        TimeConstraint(
            formula: .any([
                .atom(.difference(from: outer, to: rank, most: Bound(0, isStrict: true))),
                .atom(.difference(from: 0, to: 1, most: Bound(0)))
            ]),
            defined: [rank, outer]
        )
    }
    
    private func described(_ constraint: TimeConstraint) -> String {
        String(describing: constraint.formula)
    }
}
