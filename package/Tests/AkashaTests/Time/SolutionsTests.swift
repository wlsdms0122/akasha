//
//  SolutionsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a network's solutions are read over its components: the parts of the network that meet only at node 0.
@Suite("Solutions Tests")
struct SolutionsTests {
    // MARK: - Property
    /// Node 1 lies one to two after node 0, or five to six.
    private static let first = TimeConstraint(alternatives: [(1, 2), (5, 6)].map { least, most in
        Self.within(1, least, most)
    })
    /// Node 2 lies ten to eleven after node 0, or twenty to twenty-one.
    private static let second = TimeConstraint(alternatives: [(10, 11), (20, 21)].map { least, most in
        Self.within(2, least, most)
    })
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a choice one of whose children the bounds of a branch meet splits none of its solutions")
    func splitsNoMetChoice() throws {
        // Given
        let early = TimeAtom.difference(from: 0, to: 1, most: Bound(5))
        let late = TimeAtom.difference(from: 1, to: 0, most: Bound(-10))
        let sut = TimeNetwork(nodeCount: 3, constraints: [
            TimeConstraint(alternatives: [[early], [late]]),
            // Where node 1 is early, its first child holds already.
            TimeConstraint(alternatives: [
                [.difference(from: 0, to: 1, most: Bound(8))],
                [.difference(from: 0, to: 2, most: Bound(3))]
            ])
        ])
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1, 2]))
        
        // Then
        #expect(solutions.count == 2)
    }
    
    @Test("components are searched each on its own, so their solutions count apart against the limit")
    func componentsCountApart() throws {
        // Given
        let sut = TimeNetwork(nodeCount: 3, constraints: [Self.first, Self.second])
        
        // When
        let solutions = ResourceLimits.$current.withValue(ResourceLimits([.solutions: 3])) {
            sut.exhaustiveSolutions()
        }
        
        // Then
        let found = try #require(solutions?.found(over: [1]))
        #expect(found.count == 2)
    }
    
    @Test("a distance between two components is one node's range after node 0 less the other's")
    func distanceAcrossComponents() throws {
        // Given
        let sut = TimeNetwork(nodeCount: 3, constraints: [Self.first, Self.second]).solutions()
        
        // When
        let distance = sut.distance(from: 1, to: 2)
        
        // Then
        #expect(distance == DistanceRange(least: Bound(4), most: Bound(20)))
    }
    
    @Test("constraints added across components join them")
    func addingJoins() throws {
        // Given
        let network = TimeNetwork(nodeCount: 3, constraints: [Self.first, Self.second])
        let tie = TimeConstraint(Self.within(2, 1, 9, from: 1))
        
        // When
        let sut = network.adding([tie]).solutions()
        
        // Then
        #expect(sut.distance(from: 1, to: 2) == DistanceRange(least: Bound(4), most: Bound(9)))
        #expect(sut.distance(from: 0, to: 2) == DistanceRange(least: Bound(10), most: Bound(11)))
    }
    
    @Test("a component left with no placement leaves the network none")
    func emptyComponent() throws {
        // Given
        let never = TimeConstraint(Self.within(2, 3, 1))
        let sut = TimeNetwork(nodeCount: 3, constraints: [Self.first, never])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .empty)
        #expect(sut.solutions().isEmpty)
    }
    
    @Test("a restriction across components joins them before it holds the solutions")
    func restrictionJoins() throws {
        // Given
        let solutions = TimeNetwork(nodeCount: 3, constraints: [Self.first, Self.second]).solutions()
        let restriction = SolutionRestriction([Self.within(2, 1, 9, from: 1)])
        
        // When
        let sut = solutions.holding(restriction)
        
        // Then
        #expect(sut.distance(from: 1, to: 2) == DistanceRange(least: Bound(4), most: Bound(9)))
        #expect(sut.distance(from: 0, to: 2) == DistanceRange(least: Bound(10), most: Bound(11)))
    }
    
    @Test("a restriction none of whose atoms ties two components holds each component to its own")
    func restrictionHoldsApart() throws {
        // Given
        let solutions = TimeNetwork(nodeCount: 4, constraints: [Self.first, Self.second]).solutions()
        // Node 2 lies past node 1 in every solution, so that ties neither to the other; no constraint reads node 3.
        let order = TimeAtom.difference(from: 2, to: 1, most: Bound(0))
        let restriction = SolutionRestriction([
            Self.within(1, 5, 9) + Self.within(2, 0, 10) + [order] + Self.within(3, 7, 7)
        ])
        let none = SolutionRestriction([Self.within(1, 5, 9) + Self.within(2, 12, 19)])
        
        // When
        let sut = solutions.holding(restriction)
        
        // Then
        #expect(sut.distance(from: 1, to: 2) == DistanceRange(least: Bound(4), most: Bound(5)))
        #expect(sut.distance(from: 3, to: 2) == DistanceRange(least: Bound(3), most: Bound(3)))
        #expect(solutions.holding(none).isEmpty)
    }
    
    @Test("a list of solutions joined with single ones is kept whole past the limit, and two that multiply past it cut")
    func joinsWithinLimit() throws {
        // Given
        let networks = [1, 3, 5].compactMap { SettledNetwork(count: 2).settled(Self.within(1, $0, $0 + 1)) }
        let network = ComponentNetwork(nodeCount: 2, fixed: [], choices: [], defined: [])
        let list = ComponentSolutions(found: networks, network: network)
        let single = ComponentSolutions(found: [networks[0]], network: network)
        func joined(_ first: ComponentSolutions, _ second: ComponentSolutions) -> ComponentSolutions {
            ResourceLimits.$current.withValue(ResourceLimits([.solutions: 2])) {
                ComponentSolutions.joining(
                    [(solutions: first, numbers: [0, 1]), (solutions: second, numbers: [0, 2])],
                    into: ComponentNetwork(nodeCount: 3, fixed: [], choices: [], defined: []),
                    nodeCount: 3
                )
            }
        }
        
        // When
        let sut = [joined(list, single), joined(single, list), joined(list, list)]
        
        // Then
        #expect(sut.map(\.found.count) == [3, 3, 0])
        #expect(sut.map { $0.cut == nil } == [true, true, false])
    }
    
    @Test("a node reaches within a length of another only in a solution that has it not before a third")
    func reachesNotBefore() throws {
        // Given
        let later = TimeConstraint(alternatives: [(2, 3), (10, 11)].map { Self.within(1, $0, $1) })
        let earlier = TimeConstraint(Self.within(2, 5, 6))
        let tied = TimeConstraint(Self.within(3, 1, 2, from: 1))
        let sut = TimeNetwork(nodeCount: 5, constraints: [later, earlier, tied]).solutions()
        
        // When
        let near = sut.reaches(1, notBefore: 2, within: 4, of: 2)
        let far = sut.reaches(1, notBefore: 2, within: 5, of: 2)
        let isTied = sut.reaches(3, notBefore: 1, within: 1, of: 1)
        let free = sut.reaches(1, notBefore: 4, within: 1, of: 4)
        
        // Then
        #expect(!near)
        #expect(far)
        #expect(!isTied)
        #expect(free)
    }
    
    @Test("a node no constraint reads lies anywhere, and at no distance from itself")
    func freeNode() throws {
        // Given
        let sut = TimeNetwork(nodeCount: 4, constraints: [Self.first]).solutions()
        
        // When
        let away = sut.distance(from: 1, to: 3)
        let itself = sut.distance(from: 3, to: 3)
        
        // Then
        #expect(away == DistanceRange(least: nil, most: nil))
        #expect(itself == DistanceRange(least: Bound(0), most: Bound(0)))
    }
    
    @Test("constraints added to the solutions join the components they tie, under each solution's restriction")
    func addingKeepsRestriction() throws {
        // Given
        let solutions = TimeNetwork(nodeCount: 3, constraints: [Self.first, Self.second]).solutions()
        let restricted = solutions.holding(SolutionRestriction([Self.within(1, 5, 6)]))
        let tie = TimeConstraint(alternatives: [Self.within(2, 4, 6, from: 1), Self.within(2, 14, 16, from: 1)])
        
        // When
        let sut = restricted.adding([tie])
        
        // Then
        #expect(sut.distance(from: 0, to: 1) == DistanceRange(least: Bound(5), most: Bound(6)))
        #expect(sut.distance(from: 1, to: 2) == DistanceRange(least: Bound(4), most: Bound(16)))
    }
    
    @Test("a node past the count that added constraints define is read over the solutions with them")
    func addingDefinesNode() throws {
        // Given
        let apart = [Self.within(2, 0, 10, from: 1), Self.within(3, 3, 4, from: 2)]
        let solutions = TimeNetwork(nodeCount: 4, constraints: apart.map { TimeConstraint($0) }).solutions()
        let reached = DifferenceLink(
            from: 3,
            to: 4,
            baseFrom: 2,
            baseTo: 1,
            range: DistanceRange(least: Bound(0), most: Bound(0))
        )
        
        // When
        let sut = solutions.adding([TimeConstraint([.link(reached)])])
        
        // Then
        #expect(sut.distance(from: 1, to: 4) == DistanceRange(least: Bound(3), most: Bound(4)))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The node held `least` to `most` after `from`.
    private static func within(_ node: Int, _ least: Int, _ most: Int, from: Int = 0) -> [TimeAtom] {
        [
            .difference(from: node, to: from, most: Bound(BigInteger(-least))),
            .difference(from: from, to: node, most: Bound(BigInteger(most)))
        ]
    }
}
