//
//  LinkEliminationTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which links a distance is read without, and that it is the distance read with every one.
@Suite("Link Elimination Tests")
struct LinkEliminationTests {
    // MARK: - Property
    /// A stage starts at node 1 and stops at node 2, the next starts at node 3 and stops at node 4, and a third starts
    /// at node 5. Nodes 6 and 7 are the origins the second and the third read, node 1 that of the first.
    private static let dated: [TimeAtom] = [(1, 0), (2, 20), (3, 5), (4, 30), (5, 12)].flatMap { node, day in
        [
            TimeAtom.difference(from: 0, to: node, most: Bound(BigInteger(day + 3), isStrict: true)),
            TimeAtom.difference(from: node, to: 0, most: Bound(BigInteger(-day)))
        ]
    }
    private static let chain = [
        TimeAtom.link(DifferenceLink(from: 6, to: 3, baseFrom: 1, baseTo: 2, range: exact)),
        TimeAtom.link(DifferenceLink(from: 7, to: 5, baseFrom: 6, baseTo: 4, range: exact))
    ]
    private static let exact = DistanceRange(least: Bound(0), most: Bound(0))
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("origins that follow from one another are left out where no node read needs them")
    func leavesOutChain() throws {
        // Given
        let network = try #require(SettledNetwork(count: 8).settled(Self.dated + Self.chain))
        let sut = try #require(network.linkElimination())
        
        // When
        let unneeded = [[2, 5], [6, 4], [7, 5]].map { sut.unneeded(reading: $0) }
        
        // Then
        #expect(unneeded == [[0, 1], [1], []])
    }
    
    @Test("where an origin is held closer than its link holds it, one of those it follows from is kept for it")
    func keepsBoundNode() throws {
        // Given
        let bound = TimeAtom.difference(from: 7, to: 5, most: Bound(43))
        let network = try #require(SettledNetwork(count: 8).settled(Self.dated + Self.chain + [bound]))
        let sut = try #require(network.linkElimination())
        
        // When
        let unneeded = sut.unneeded(reading: [2, 5])
        
        // Then
        // Settling carries the bound on node 7 through its link onto node 6 and node 4.
        #expect(unneeded == [1])
    }
    
    @Test("a distance read without the links it does not need is the one read with them, in random networks")
    func readsAsWhole() throws {
        // Given
        var generator = SeededGenerator(seed: 41)
        var eliminatedCount = 0
        for _ in 0..<150 {
            let atoms = Self.system(using: &generator)
            guard let network = SettledNetwork(count: 7).settled(atoms) else { continue }
            
            let sut = network.linkElimination()
            for (from, to) in [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (1, 6)] {
                // When
                let distance = network.distance(from: from, to: to, by: sut)
                
                // Then
                #expect(distance == network.distance(from: from, to: to))
                eliminatedCount += sut?.unneeded(reading: [from, to]).count ?? 0
            }
        }
        #expect(eliminatedCount > 100)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Bounds on some of nodes 1 to 6, a few between two of them, and one to three links among them.
    private static func system(using generator: inout SeededGenerator) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        for node in 1..<7 where Int.random(in: 0..<10, using: &generator) < 6 {
            let least = Int.random(in: 0..<20, using: &generator)
            let most = least + Int.random(in: 0..<6, using: &generator)
            atoms.append(.difference(from: node, to: 0, most: Bound(BigInteger(-least))))
            atoms.append(.difference(from: 0, to: node, most: Bound(BigInteger(most + 1), isStrict: true)))
        }
        for _ in 0..<Int.random(in: 0..<3, using: &generator) {
            let nodes = Array(1..<7).shuffled(using: &generator)
            let most = BigInteger(Int.random(in: 0..<9, using: &generator))
            let isStrict = Bool.random(using: &generator)
            atoms.append(.difference(from: nodes[0], to: nodes[1], most: Bound(most, isStrict: isStrict)))
        }
        for _ in 0..<Int.random(in: 1..<4, using: &generator) {
            let nodes = Array(0..<7).shuffled(using: &generator)
            let least = Int.random(in: -2..<3, using: &generator)
            let length = [0, 0, 1, 3].randomElement(using: &generator) ?? 0
            let range = DistanceRange(
                least: length == 3 ? nil : Bound(BigInteger(least)),
                most: Bound(BigInteger(least + length), isStrict: length > 0)
            )
            atoms.append(.link(DifferenceLink(
                from: nodes[0],
                to: nodes[1],
                baseFrom: nodes[2],
                baseTo: nodes[3],
                range: range
            )))
        }
        
        return atoms
    }
}
