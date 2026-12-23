//
//  PlacementProblemTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// When two networks give one problem for the constraints added to them.
@Suite("Placement Problem Tests")
struct PlacementProblemTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("networks alike on the components the constraints read give one problem, whatever their nodes are numbered")
    func isEqualPastOthers() {
        // Given
        // The second holds a component more, on nodes 1 and 2, and so its others two numbers on.
        let network = network(from: 1, most: 9)
        let shifted = self.network(from: 3, most: 9, beside: [
            TimeConstraint([.difference(from: 0, to: 1, most: Bound(4)), .difference(from: 1, to: 2, most: Bound(4))])
        ])
        
        // When
        let sut = network.problem(adding: added(from: 1, free: 40), by: network.projections)
        let other = shifted.problem(adding: added(from: 3, free: 50), by: shifted.projections)
        
        // Then
        #expect(sut == other)
        #expect(sut.hashValue == other.hashValue)
    }
    
    @Test("a bound the constraints may reach, or a constraint of another bound, makes another problem")
    func differsByInput() {
        // Given
        let network = network(from: 1, most: 9)
        let looser = self.network(from: 1, most: 10)
        
        // When
        let sut = network.problem(adding: added(from: 1, free: 40), by: network.projections)
        let others = [
            looser.problem(adding: added(from: 1, free: 40), by: looser.projections),
            network.problem(adding: added(from: 1, free: 40, most: -4), by: network.projections)
        ]
        
        // Then
        #expect(!others.contains(sut))
    }
    
    @Test("bounds between the nodes a choice reads, or the choice itself, make another problem where they differ")
    func differsByCore() {
        // Given
        // The constraint reads node 3 and one of its own alone, so that no other bound shows a core's.
        let added = Array(added(from: 1, free: 40).suffix(1))
        let network = network(from: 1, most: 9, beside: [choice(-1)])
        let others = [
            self.network(from: 1, most: 10, beside: [choice(-1)]),
            self.network(from: 1, most: 9, beside: [choice(-2)])
        ]
        
        // When
        let sut = network.problem(adding: added, by: network.projections)
        let problems = others.map { $0.problem(adding: added, by: $0.projections) }
        
        // Then
        #expect(!problems.contains(sut))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Three nodes in a chain from `first`, the last at most `most` after the second, with `constraints` beside.
    private func network(from first: Int, most: BigInteger, beside constraints: [TimeConstraint] = []) -> TimeNetwork {
        TimeNetwork(nodeCount: 6, constraints: constraints + [
            TimeConstraint([
                .difference(from: 0, to: first, most: Bound(8)),
                .difference(from: first, to: first + 1, most: Bound(8)),
                .difference(from: first + 1, to: first + 2, most: Bound(most))
            ])
        ])
    }
    
    /// The third node of the chain from 1 before the second, or after it by `most` back.
    private func choice(_ most: BigInteger) -> TimeConstraint {
        TimeConstraint(alternatives: [
            [.difference(from: 2, to: 3, most: Bound(-1))],
            [.difference(from: 3, to: 2, most: Bound(most))]
        ])
    }
    
    /// The last of the chain from `first` past its first node, and before or after a node of the constraints' own.
    private func added(from first: Int, free: Int, most: BigInteger = -5) -> [TimeConstraint] {
        [
            TimeConstraint([.difference(from: first + 2, to: first, most: Bound(most))]),
            TimeConstraint(alternatives: [
                [.difference(from: first + 2, to: free, most: Bound(-1))],
                [.difference(from: free, to: first + 2, most: Bound(-1))]
            ])
        ]
    }
}
