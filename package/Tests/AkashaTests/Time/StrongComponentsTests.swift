//
//  StrongComponentsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which nodes a network holds a finite distance apart, and the order the bounds between the others run in.
@Suite("Strong Components Tests")
struct StrongComponentsTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("nodes bounded after each other are of one component, and a component held after another comes after it")
    func ordersComponents() throws {
        // Given
        // Nodes 1 and 2 lie within 5 of each other at or after node 3, which lies at or after node 0; node 4 lies at
        // or before node 0.
        let network = try #require(SettledNetwork(count: 5).settled([
            .difference(from: 1, to: 2, most: Bound(5)),
            .difference(from: 2, to: 1, most: Bound(0)),
            .difference(from: 1, to: 3, most: Bound(0)),
            .difference(from: 3, to: 0, most: Bound(0)),
            .difference(from: 0, to: 4, most: Bound(0))
        ]))
        
        // When
        let sut = StrongComponents(of: network.matrix, tying: [])
        
        // Then
        #expect(sut.members == [[4], [0], [3], [1, 2]])
        #expect(sut.anchor == 1)
    }
    
    @Test("nodes a link reads are of one component with every node the bounds hold between them")
    func tiesLinkedNodes() throws {
        // Given
        // Node 2 lies at or after node 1 and node 3 at or after node 2, and the link reads nodes 1, 3 and 4.
        let network = try #require(SettledNetwork(count: 6).settled([
            .difference(from: 2, to: 1, most: Bound(0)),
            .difference(from: 3, to: 2, most: Bound(0))
        ]))
        let link = DifferenceLink(
            from: 1,
            to: 3,
            baseFrom: 1,
            baseTo: 4,
            range: DistanceRange(least: Bound(0), most: nil)
        )
        
        // When
        let sut = StrongComponents(of: network.matrix, tying: [.link(link)])
        
        // Then
        #expect(sut.members.map { Set($0) }.contains([1, 2, 3, 4]))
        #expect(sut.members.count == 3)
    }
    
    // MARK: - Public
    // MARK: - Private
}
