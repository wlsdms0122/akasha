//
//  TimeNetworkTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

// How a search for a placement ends: found, none left, or cut at its visit limit.
@Suite("Time Network Tests")
struct TimeNetworkTests {
    // MARK: - Property
    // Node 2 lies before node 1 or after it, both of which a placement meets.
    private static let free = TimeConstraint(alternatives: [
        [.difference(from: 1, to: 2, most: Bound(-1))],
        [.difference(from: 2, to: 1, most: Bound(-1))]
    ])
    // Three alternatives over nodes 3 and 4, each of which no placement meets, though each atom alone may hold.
    private static let broken = TimeConstraint(alternatives: [-5, -6, -7].map { most in
        [.difference(from: 3, to: 4, most: Bound(most)), .difference(from: 4, to: 3, most: Bound(most))]
    })
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a search that runs out of visits is cut, not left with none")
    func cutIsNotEmpty() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free, Self.broken], visitLimit: 1)
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .cut)
        #expect(sut.hasHistory)
    }
    
    @Test("the same search with visits enough finds none left")
    func emptyWithVisitsEnough() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free, Self.broken])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .empty)
        #expect(!sut.hasHistory)
    }
    
    @Test("a search that meets a placement finds it")
    func findsPlacement() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free])
        
        // When
        let searched = sut.searched()
        
        // Then
        #expect(searched.outcome == .found)
        #expect(searched.solutions.count == 2)
    }
    
    @Test("a cut solution search stands for its placements with the network without its choices")
    func cutSolutionSearch() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free], visitLimit: 1)
        
        // When
        let searched = sut.searched()
        
        // Then
        #expect(searched.outcome == .cut)
        #expect(searched.solutions.count == 1)
    }
    
    // MARK: - Public
    // MARK: - Private
}
