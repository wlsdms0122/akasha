//
//  HistorySideTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The histories of one side of an `open` item, read past the solutions a search collects.
@Suite("History Side Tests")
struct HistorySideTests {
    // MARK: - Property
    /// Nodes 1 to 3 each lie one to two after node 0, or five to six, and within a hundred of each other: eight
    /// solutions of one component.
    private static let apart = (1...3).map { node in
        TimeConstraint(alternatives: [(1, 2), (5, 6)].map { least, most in
            [.difference(from: node, to: 0, most: Bound(-least)), .difference(from: 0, to: node, most: Bound(most))]
        })
    } + [TimeConstraint([.difference(from: 1, to: 2, most: Bound(100)), .difference(from: 2, to: 3, most: Bound(100))])]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the histories admitting a constraint are read whole past the solutions limit")
    func admitsPastLimit() throws {
        // Given
        let limits = ResourceLimits([.solutions: 2])
        let sut = ResourceLimits.$current.withValue(limits) { Self.side() }
        let late = TimeConstraint([.difference(from: 1, to: 0, most: Bound(-5))])
        
        // When
        let ranges = try ResourceLimits.$current.withValue(limits) {
            let solutions = try sut.admitting([late])
            
            return [1, 2].map { solutions?.distance(from: 0, to: $0) }
        }
        
        // Then
        #expect(ranges == [
            DistanceRange(least: Bound(5), most: Bound(6)),
            DistanceRange(least: Bound(1), most: Bound(6))
        ])
        #expect(limits.reached.isEmpty)
    }
    
    @Test("a constraint no history of the side meets admits none")
    func admitsNone() throws {
        // Given
        let sut = Self.side()
        let never = TimeConstraint([.difference(from: 1, to: 0, most: Bound(-7))])
        
        // When
        let solutions = try sut.admitting([never])
        
        // Then
        #expect(solutions == nil)
    }
    
    @Test("a constraint whose search stops leaves the side's histories unread")
    func stoppedSearch() {
        // Given
        let limits = ResourceLimits([.visits: 1])
        let sut = ResourceLimits.$current.withValue(limits) { Self.side() }
        let late = TimeConstraint([.difference(from: 1, to: 0, most: Bound(-5))])
        
        // When
        let read = ResourceLimits.$current.withValue(limits) { Result { try sut.admitting([late]) } }
        
        // Then
        #expect(throws: UndecidedSearch.self) { try read.get() }
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func side() -> HistorySide {
        let network = TimeNetwork(nodeCount: 4, constraints: apart)
        
        return HistorySide(network: network, solutions: network.solutions(), choices: [])
    }
}
