//
//  LinearRelaxationTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a relaxation held over one network after another reads each as one made for it alone does, whatever it holds
/// from those before, and when a real placement meets a network's links and bounds.
@Suite("Linear Relaxation Tests")
struct LinearRelaxationTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a relaxation read for one random network after another reads each as a new one does")
    func readsNextNetwork() {
        // Given
        var generator = SeededGenerator(seed: 5)
        let networks = (0..<300).map { _ in Self.network(using: &generator) }
        var sut = LinearRelaxation()
        
        // When
        var misread: [Int] = []
        var feasible = 0
        for (index, network) in networks.enumerated() {
            sut.hold(network, reading: [1, 2])
            var new = LinearRelaxation(of: network, reading: [1, 2])
            let isFeasible = sut.isFeasible()
            let placement = sut.placement
            feasible += isFeasible ? 1 : 0
            let isMet = !isFeasible || placement.meets(network.links, in: network.matrix)
            let isAlike = isFeasible == new.isFeasible()
                && sut.range(from: 1, to: 2) == new.range(from: 1, to: 2)
                && sut.range(from: 0, to: 1) == new.range(from: 0, to: 1)
            if !isMet || !isAlike {
                misread.append(index)
            }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(feasible > 60 && feasible < 295, "\(feasible) of 300 feasible")
    }
    
    @Test("a placement meets a network where it places each node its links read within its bounds and links")
    func meetsNetwork() throws {
        // Given
        let zero = DistanceRange(least: Bound(0), most: Bound(0))
        let link = DifferenceLink(from: 0, to: 1, baseFrom: 1, baseTo: 2, range: zero)
        let network = try #require(SettledNetwork(count: 3).settled([
            .difference(from: 0, to: 1, most: Bound(4, isStrict: true)),
            .difference(from: 1, to: 0, most: Bound(0)),
            .link(link)
        ]))
        let sut = [[3, 6], [4, 8], [3, 5]].map { instants in
            RealPlacement(instants: [1: DeltaRational(Rational(instants[0])), 2: DeltaRational(Rational(instants[1]))])
        }
        
        // When
        let met = sut.map { $0.meets(network.links, in: network.matrix) }
        let partial = RealPlacement(instants: [1: .zero]).meets(network.links, in: network.matrix)
        
        // Then
        #expect(met == [true, false, false])
        #expect(!partial)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Nodes 1 to 4 within 12 after node 0 under random differences, and one to three links settled under no other
    /// bound, so that nothing checks one against the other.
    private static func network(using generator: inout SeededGenerator) -> SettledNetwork {
        let node = { (generator: inout SeededGenerator) in Int.random(in: 0...4, using: &generator) }
        let bound = { (range: ClosedRange<Int>, generator: inout SeededGenerator) in
            Bound(BigInteger(Int.random(in: range, using: &generator)), isStrict: Bool.random(using: &generator))
        }
        var differences: [TimeAtom] = (1...4).flatMap { node -> [TimeAtom] in
            [.difference(from: node, to: 0, most: Bound(0)), .difference(from: 0, to: node, most: Bound(12))]
        }
        for _ in 0..<4 {
            let most = bound(1...8, &generator)
            differences.append(.difference(from: node(&generator), to: node(&generator), most: most))
        }
        let links = (0..<Int.random(in: 1...3, using: &generator)).map { _ in
            let least = bound(-4...4, &generator)
            
            return TimeAtom.link(DifferenceLink(
                from: node(&generator),
                to: node(&generator),
                baseFrom: node(&generator),
                baseTo: node(&generator),
                range: DistanceRange(least: least, most: Bound(least.value + 1))
            ))
        }
        let empty = SettledNetwork(count: 5)
        guard let bounded = empty.settled(differences), let linked = empty.settled(links) else { return empty }
        
        return linked.holding(bounded.matrix)
    }
}
