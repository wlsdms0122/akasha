//
//  ConstraintFoldTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What the bounds of a network's atoms outside every disjunction decide is folded before its components are split.
@Suite("Constraint Fold Tests")
struct ConstraintFoldTests {
    // MARK: - Property
    /// Node 1 lies zero to ten after node 0, and node 2 does too.
    private static let bounded = TimeConstraint([1, 2].flatMap { node in
        [.difference(from: node, to: 0, most: Bound(0)), .difference(from: 0, to: node, most: Bound(10))]
    })
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an atom the bounds entail inside a child is taken as true, and the child no longer reads its nodes")
    func entailedAtom() {
        // Given
        let choice = TimeConstraint(alternatives: [
            [.difference(from: 0, to: 1, most: Bound(20)), .difference(from: 2, to: 3, most: Bound(5))],
            [.difference(from: 3, to: 2, most: Bound(-1))]
        ])
        
        // When
        let sut = Self.fold([Self.bounded, choice])
        
        // Then
        #expect(sut.choices.count == 1)
        #expect(Set(sut.choices.flatMap(\.nodes)) == [2, 3])
    }
    
    @Test("an atom the bounds rule out inside a child is taken as false, and the child no longer reads its nodes")
    func refutedAtom() {
        // Given
        let inner = TimeFormula.any([
            .atom(.difference(from: 1, to: 0, most: Bound(-20))),
            .atom(.difference(from: 3, to: 0, most: Bound(-4)))
        ])
        let child = TimeFormula.all([inner, .atom(.difference(from: 3, to: 2, most: Bound(0)))])
        let choice = TimeConstraint(formula: .any([child, .atom(.difference(from: 0, to: 3, most: Bound(2)))]))
        
        // When
        let sut = Self.fold([Self.bounded, choice])
        
        // Then
        #expect(sut.choices.count == 1)
        #expect(Set(sut.choices.flatMap(\.nodes)) == [0, 2, 3])
    }
    
    @Test("a choice the bounds leave one child holds by it, and its atoms then decide another choice")
    func forcedChoice() {
        // Given
        let later = TimeConstraint(alternatives: [
            [.difference(from: 0, to: 2, most: Bound(3))],
            [.difference(from: 0, to: 4, most: Bound(1))]
        ])
        let first = TimeConstraint(alternatives: [
            [.difference(from: 1, to: 0, most: Bound(-20))],
            [.difference(from: 2, to: 0, most: Bound(-5))]
        ])
        
        // When
        let sut = Self.fold([Self.bounded, later, first])
        
        // Then
        #expect(sut.choices.isEmpty)
        #expect(sut.atoms.suffix(2) == [
            .difference(from: 2, to: 0, most: Bound(-5)),
            .difference(from: 0, to: 4, most: Bound(1))
        ])
    }
    
    @Test("a choice every child of which the bounds rule out is left as it is, and the search finds no placement")
    func failedChoice() {
        // Given
        let choice = TimeConstraint(alternatives: [
            [.difference(from: 1, to: 0, most: Bound(-20))],
            [.difference(from: 0, to: 2, most: Bound(-1))]
        ])
        
        // When
        let sut = Self.fold([Self.bounded, choice])
        
        // Then
        #expect(sut.choices.count == 1)
        #expect(TimeNetwork(nodeCount: 3, constraints: [Self.bounded, choice]).outcome == .empty)
    }
    
    @Test("a definition one of whose children the bounds meet is dropped")
    func metDefinition() {
        // Given
        let definition = TimeConstraint(
            formula: .disjunction([
                .atom(.difference(from: 3, to: 0, most: Bound(0))),
                .atom(.difference(from: 0, to: 1, most: Bound(20)))
            ]),
            defined: [3]
        )
        
        // When
        let sut = Self.fold([Self.bounded, definition])
        
        // Then
        #expect(sut.choices.isEmpty)
        #expect(sut.atoms.count == 4)
    }
    
    @Test("a definition whose other children the bounds rule out holds by its first")
    func forcedDefinition() {
        // Given
        let definition = TimeConstraint(
            formula: .disjunction([
                .atom(.difference(from: 3, to: 0, most: Bound(0))),
                .atom(.difference(from: 1, to: 0, most: Bound(-20)))
            ]),
            defined: [3]
        )
        
        // When
        let sut = Self.fold([Self.bounded, definition])
        
        // Then
        #expect(sut.choices.isEmpty)
        #expect(sut.atoms.last == .difference(from: 3, to: 0, most: Bound(0)))
    }
    
    @Test("a definition whose first child the bounds rule out is left an ordinary choice")
    func definitionWithoutFirst() {
        // Given
        let definition = TimeConstraint(
            formula: .disjunction([
                .atom(.difference(from: 1, to: 0, most: Bound(-20))),
                .atom(.difference(from: 2, to: 4, most: Bound(1))),
                .atom(.difference(from: 4, to: 2, most: Bound(1)))
            ]),
            defined: [1]
        )
        
        // When
        let sut = Self.fold([Self.bounded, definition])
        
        // Then
        #expect(sut.choices.count == 1)
        #expect(sut.choices.first?.disjuncts.count == 2)
        #expect(sut.choices.first?.isDefinition == false)
    }
    
    @Test("two groups a choice reads are searched apart once the bounds decide its child that joins them")
    func splitGroups() {
        // Given
        let sut = [Self.tie(most: -50), Self.tie(most: 5)].map { tie in
            TimeNetwork(nodeCount: 3, constraints: [Self.bounded] + Self.apart + [tie])
        }
        
        // When
        let solutions = ResourceLimits.$current.withValue(ResourceLimits([.solutions: 3])) {
            sut.map { $0.exhaustiveSolutions() }
        }
        
        // Then
        #expect(solutions[0] != nil)
        #expect(solutions[1] == nil)
    }
    
    @Test("two components a choice added reads are kept apart once the bounds decide its child that joins them")
    func splitAdded() {
        // Given
        let sut = TimeNetwork(nodeCount: 3, constraints: [Self.bounded] + Self.apart)
        
        // When
        let solutions = ResourceLimits.$current.withValue(ResourceLimits([.solutions: 3])) {
            [Self.tie(most: -50), Self.tie(most: 5)].map { tie in sut.adding([tie]).exhaustiveSolutions() }
        }
        
        // Then
        #expect(solutions[0] != nil)
        #expect(solutions[1] == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Node 1 lies one to two after node 0 or five to six, and node 2 five to six or eight to nine: two solutions each.
    private static var apart: [TimeConstraint] {
        [(node: 1, ranges: [(1, 2), (5, 6)]), (node: 2, ranges: [(5, 6), (8, 9)])].map { node, ranges in
            TimeConstraint(alternatives: ranges.map { least, most in
                [.difference(from: node, to: 0, most: Bound(-least)), .difference(from: 0, to: node, most: Bound(most))]
            })
        }
    }
    
    /// Node 2 lies at most `most` after node 1, or at least three after node 0, which both ranges of node 2 meet.
    private static func tie(most: Int) -> TimeConstraint {
        TimeConstraint(alternatives: [
            [.difference(from: 1, to: 2, most: Bound(BigInteger(most)))],
            [.difference(from: 2, to: 0, most: Bound(-3))]
        ])
    }
    
    private static func fold(_ constraints: [TimeConstraint]) -> ConstraintFold {
        let (atoms, choices) = ComponentNetwork.split(constraints)
        
        return ConstraintFold(atoms: atoms, choices: choices, nodeCount: 5, held: [])
    }
}
