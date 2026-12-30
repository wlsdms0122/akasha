//
//  ChoiceEliminationTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which choices the places of nodes are read without, and that a distance so read is the one over every solution.
@Suite("Choice Elimination Tests")
struct ChoiceEliminationTests {
    // MARK: - Property
    /// Node 1 lies up to 5 after node 0, node 2 from 5 to 9, and node 3 at 1 or 2.
    private static let bounds = within(1, 0, 5) + within(2, 5, 9) + within(3, 1, 2)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a choice one child of which follows but for a node of its own is left out, unless that node is read")
    func leavesOutIdleChoice() throws {
        // Given
        let choice = Self.choice([Self.within(3, 1, 1) + Self.order(1, 2)], [Self.within(3, 2, 2) + Self.order(2, 1)])
        let network = try #require(SettledNetwork(count: 4).settled(Self.bounds))
        let sut = ChoiceElimination(of: [choice], in: network)
        
        // When
        let unneeded = [[1, 2], [3]].map { sut.unneeded(reading: $0) }
        
        // Then
        #expect(unneeded == [[0], []])
    }
    
    @Test("a choice is kept where another reads its node, and where none of its children follows")
    func keepsReadChoice() throws {
        // Given
        let network = try #require(SettledNetwork(count: 4).settled(Self.bounds))
        let first = Self.choice([Self.within(3, 1, 1) + Self.order(1, 2)], [Self.within(3, 2, 2)])
        let second = Self.choice([Self.within(3, 1, 1) + Self.within(1, 0, 2)], [Self.within(1, 3, 5)])
        let sut = ChoiceElimination(of: [first, second], in: network)
        
        // When
        let unneeded = sut.unneeded(reading: [1, 2])
        
        // Then
        #expect(unneeded.isEmpty)
    }
    
    @Test("where a choice is kept, one it reads a node of is kept with it, and one it does not is left out")
    func keepsWhatItReads() throws {
        // Given
        let bounds = Self.bounds + Self.within(4, 1, 2) + Self.within(5, 1, 2)
        let network = try #require(SettledNetwork(count: 6).settled(bounds))
        // The first reads the node of the second in its other child, so the second is idle once the first is left out.
        let sut = ChoiceElimination(of: [
            Self.choice([Self.within(3, 1, 1)], [Self.within(3, 2, 2) + Self.within(4, 1, 1)]),
            Self.choice([Self.within(4, 1, 1) + Self.order(1, 2)], [Self.within(4, 2, 2)]),
            Self.choice([Self.within(5, 1, 1)], [Self.within(5, 2, 2) + Self.order(2, 1)])
        ], in: network)
        
        // When
        let unneeded = [[1, 2], [3], [4]].map { sut.unneeded(reading: $0) }
        
        // Then
        #expect(unneeded == [[0, 1, 2], [2], [0, 2]])
    }
    
    @Test("a distance read where the search was cut is the one over every solution, in random networks")
    func readsAsWhole() throws {
        // Given
        var generator = SeededGenerator(seed: 23)
        var cutCount = 0
        for _ in 0..<120 {
            let network = TimeNetwork(nodeCount: 9, constraints: Self.system(using: &generator))
            let whole = network.solutions()
            let sut = ResourceLimits.$current.withValue(ResourceLimits([.solutions: 1])) { network.solutions() }
            cutCount += whole.found(over: [1])?.count ?? 0 > 1 ? 1 : 0
            for (from, to) in [(0, 1), (1, 2), (2, 3), (3, 4), (4, 1), (0, 6)] {
                // When
                let distance = sut.distance(from: from, to: to)
                
                // Then
                #expect(distance == whole.distance(from: from, to: to))
            }
        }
        #expect(cutCount > 40)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func within(_ node: Int, _ least: Int, _ most: Int) -> [TimeAtom] {
        [
            .difference(from: node, to: 0, most: Bound(BigInteger(-least))),
            .difference(from: 0, to: node, most: Bound(BigInteger(most)))
        ]
    }
    
    /// The node `first` lies no later than the node `second`.
    private static func order(_ first: Int, _ second: Int) -> [TimeAtom] {
        [.difference(from: second, to: first, most: Bound(0))]
    }
    
    private static func choice(_ children: [[TimeAtom]]...) -> SearchChoice {
        SearchChoice(children.map { .conjunction($0.flatMap { $0 }.map(TimeFormula.atom)) }, isDefinition: false)
    }
    
    /// Nodes 1 to 4 within bounds, at times tied by a link, and up to four choices, each with a number of its own, a
    /// node from 5 on, or one it shares, that says which of two orders or links it holds by.
    private static func system(using generator: inout SeededGenerator) -> [TimeConstraint] {
        var constraints = (1..<5).map { node in
            let least = Int.random(in: 0..<12, using: &generator)
            
            return TimeConstraint(within(node, least, least + Int.random(in: 0..<9, using: &generator)))
        }
        func link(_ least: Int?, _ most: Int, _ nodes: [Int]) -> TimeAtom {
            .link(DifferenceLink(
                from: nodes[0],
                to: nodes[1],
                baseFrom: nodes[2],
                baseTo: nodes[3],
                range: DistanceRange(least: least.map { Bound(BigInteger($0)) }, most: Bound(BigInteger(most)))
            ))
        }
        if Bool.random(using: &generator) {
            constraints.append(TimeConstraint([link(-3, 3, Array(1..<5).shuffled(using: &generator))]))
        }
        for index in 0..<Int.random(in: 1..<5, using: &generator) {
            let mark = Int.random(in: 0..<4, using: &generator) == 0 ? 5 : 5 + index
            let ways = [1, 2].map { value in
                let nodes = Array(1..<5).shuffled(using: &generator)
                let length = Int.random(in: 0..<14, using: &generator)
                let body = Bool.random(using: &generator)
                    ? .difference(from: nodes[0], to: nodes[1], most: Bound(BigInteger(length)))
                    : link(nil, length, nodes)
                
                return within(mark, value, value) + [body]
            }
            constraints.append(TimeConstraint(alternatives: ways))
        }
        
        return constraints
    }
}
