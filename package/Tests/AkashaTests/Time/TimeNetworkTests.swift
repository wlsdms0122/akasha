//
//  TimeNetworkTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a search for a placement ends: found, none left, stopped at its visit limit, or settled with no placement found.
@Suite("Time Network Tests")
struct TimeNetworkTests {
    // MARK: - Property
    private static let seeds: [UInt64] = [1, 7, 42, 99, 2026]
    /// Node 2 lies before node 1 or after it, both of which a placement meets.
    private static let free = TimeConstraint(alternatives: [
        [.difference(from: 1, to: 2, most: Bound(-1))],
        [.difference(from: 2, to: 1, most: Bound(-1))]
    ])
    /// Node 1 lies one to two after node 0, or five to six.
    private static let apart = TimeConstraint(alternatives: [(1, 2), (5, 6)].map { least, most in
        [.difference(from: 1, to: 0, most: Bound(-least)), .difference(from: 0, to: 1, most: Bound(most))]
    })
    /// Node 1 lies at most 0, or node 2 does, both of which a placement under either alternative of `free` meets.
    private static let either = TimeConstraint(alternatives: [
        [.difference(from: 0, to: 1, most: Bound(0))],
        [.difference(from: 0, to: 2, most: Bound(0))]
    ])
    /// Three alternatives over nodes 3 to 5, each a cycle of three differences that no placement meets, though every
    /// two of its atoms may hold together.
    private static let broken = TimeConstraint(alternatives: [-5, -6, -7].map { most in
        [
            .difference(from: 3, to: 4, most: Bound(most)),
            .difference(from: 4, to: 5, most: Bound(most)),
            .difference(from: 5, to: 3, most: Bound(most))
        ]
    })
    /// Three alternatives over nodes 3 and 4, each two differences that close a negative cycle together, though each
    /// alone may hold.
    private static let paired = TimeConstraint(alternatives: [-5, -6, -7].map { most in
        [.difference(from: 3, to: 4, most: Bound(most)), .difference(from: 4, to: 3, most: Bound(most))]
    })
    /// Node 4 lies exactly one before node 3, two differences that close a cycle of length zero, or a number past
    /// `Int`'s range.
    private static let tight = TimeConstraint(alternatives: [
        [.difference(from: 3, to: 4, most: Bound(-1)), .difference(from: 4, to: 3, most: Bound(1))],
        [.never]
    ])
    /// Nodes 1 to 3 lie one after another within the first granule, which only real instants meet.
    private static let crowded = [
        TimeConstraint([.difference(from: 1, to: 0, most: Bound(0))]),
        TimeConstraint([.difference(from: 2, to: 1, most: Bound(0, isStrict: true))]),
        TimeConstraint([.difference(from: 3, to: 2, most: Bound(0, isStrict: true))]),
        TimeConstraint([.difference(from: 0, to: 3, most: Bound(1, isStrict: true))])
    ]
    /// Node 2 lies after node 1 by as much as node 4 after node 3, and by one more: settled one at a time, neither
    /// bounds a distance left free, so the network settles though no placement meets both.
    private static let clashing = [0, 1].map { extra in
        TimeConstraint([.link(DifferenceLink(
            from: 1,
            to: 2,
            baseFrom: 3,
            baseTo: 4,
            range: DistanceRange(least: Bound(extra), most: Bound(extra))
        ))])
    }
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a search that runs out of visits stops, not left with none")
    func cutIsNotEmpty() {
        // Given
        let tie = TimeConstraint([.difference(from: 2, to: 3, most: Bound(100))])
        let sut = TimeNetwork(nodeCount: 6, constraints: [Self.free, Self.broken, tie])
        
        // When
        let searched = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) {
            (outcome: sut.outcome, hasHistory: sut.hasHistory)
        }
        
        // Then
        #expect(searched.outcome == .stopped)
        #expect(searched.hasHistory)
    }
    
    @Test("the same search with visits enough finds none left")
    func emptyWithVisitsEnough() {
        // Given
        let sut = TimeNetwork(nodeCount: 6, constraints: [Self.free, Self.broken])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .empty)
        #expect(!sut.hasHistory)
    }
    
    @Test("a child whose two differences close a negative cycle together is ruled out before the search branches")
    func rulesOutPairedChild() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free, Self.paired])
        
        // When
        let outcome = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) { sut.outcome }
        
        // Then
        #expect(outcome == .empty)
    }
    
    @Test("a child whose two differences close a cycle of length zero is kept")
    func keepsZeroCycleChild() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.tight])
        
        // When
        let outcome = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) { sut.outcome }
        
        // Then
        #expect(outcome == .found)
    }
    
    @Test("a search that meets a placement finds it")
    func findsPlacement() {
        // Given
        let sut = Self.component(of: [Self.free])
        
        // When
        let searched = sut.searched()
        
        // Then
        #expect(searched.outcome == .found)
        #expect(searched.solutions.found.count == 2)
        #expect(searched.solutions.cut == nil)
    }
    
    @Test("a stopped solution search holds its placements within the network without its choices")
    func cutSolutionSearch() {
        // Given
        let sut = Self.component(of: [Self.free])
        
        // When
        let searched = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) { sut.searched() }
        
        // Then
        #expect(searched.outcome == .stopped)
        #expect(searched.solutions.found.isEmpty)
        #expect(searched.solutions.cut?.outer.count == 1)
        #expect(searched.solutions.cut?.limit == .visits)
    }
    
    @Test("a distance the solutions found bound as the network without its choices does is read without the limit")
    func provenDistance() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free])
        let limits = ResourceLimits([.solutions: 1])
        
        // When
        let distance = ResourceLimits.$current.withValue(limits) { sut.solutions().distance(from: 0, to: 3) }
        
        // Then
        #expect(distance == DistanceRange(least: nil, most: nil))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("a distance the solutions found bound more tightly is searched for the rest")
    func searchedDistance() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free])
        let limits = ResourceLimits([.solutions: 1])
        
        // When
        let distance = ResourceLimits.$current.withValue(limits) { sut.solutions().distance(from: 1, to: 2) }
        
        // Then
        #expect(distance == DistanceRange(least: nil, most: nil))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("a distance searched for the rest is the one every solution gives, within the network without its choices")
    func narrowedDistance() {
        // Given
        let sut = TimeNetwork(nodeCount: 2, constraints: [Self.apart])
        let limits = ResourceLimits([.solutions: 1])
        
        // When
        let distance = ResourceLimits.$current.withValue(limits) { sut.solutions().distance(from: 0, to: 1) }
        
        // Then
        #expect(distance == DistanceRange(least: Bound(1), most: Bound(6)))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("a distance searched for the rest is read over the solutions as a restriction gives them")
    func restrictedDistance() {
        // Given
        let sut = TimeNetwork(nodeCount: 2, constraints: [Self.apart])
        let limits = ResourceLimits([.solutions: 1])
        let restriction = SolutionRestriction([[.difference(from: 0, to: 1, most: Bound(5))]])
        
        // When
        let distance = ResourceLimits.$current.withValue(limits) {
            sut.solutions().holding(restriction).distance(from: 0, to: 1)
        }
        
        // Then
        #expect(distance == DistanceRange(least: Bound(1), most: Bound(5)))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("a distance whose search for the rest stops is read from the network without its choices")
    func stoppedDistance() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: [Self.free])
        let limits = ResourceLimits([.visits: 1])
        
        // When
        let distance = ResourceLimits.$current.withValue(limits) { sut.solutions().distance(from: 1, to: 2) }
        
        // Then
        #expect(distance == DistanceRange(least: nil, most: nil))
        #expect(limits.reached == [.visits])
    }
    
    @Test("a placement within one granule is found among real instants")
    func findsRealPlacement() {
        // Given
        let sut = TimeNetwork(nodeCount: 4, constraints: Self.crowded)
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .found)
    }
    
    @Test("a settled network whose links no real placement meets is left with none")
    func refutesLinkedLeaf() {
        // Given
        let sut = TimeNetwork(nodeCount: 5, constraints: Self.clashing)
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .empty)
        #expect(!sut.hasHistory)
    }
    
    @Test("a network of differences and links whose linear relaxation has a placement is found, though none is built")
    func placesByRelaxation() {
        // Given
        // Twice node 1, `(1 - 0) - (0 - 1)`, is 5: node 1 lies at 5/2, no instant a built placement holds.
        let sut = TimeNetwork(nodeCount: 2, constraints: [Self.doubled(least: Bound(5), most: Bound(5))])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .found)
    }
    
    @Test("a child whose links no real placement meets leaves no solution")
    func dropsRefutedSolutions() {
        // Given
        // Node 1 lies 1 after node 0, or 5 with the two links of `clashing`, which no placement meets together.
        let links = Self.clashing.map(\.formula)
        let sut = TimeNetwork(nodeCount: 5, constraints: [
            TimeConstraint(formula: .disjunction([1, 5].map { at in
                .conjunction([
                    .atom(.difference(from: 0, to: 1, most: Bound(at))),
                    .atom(.difference(from: 1, to: 0, most: Bound(-at)))
                ] + (at == 5 ? links : []))
            }))
        ])
        
        // When
        let solutions = sut.solutions()
        
        // Then
        #expect(solutions.distance(from: 0, to: 1) == DistanceRange(least: Bound(1), most: Bound(1)))
    }
    
    @Test("a network holding an unknown condition is unconfirmed, though it may hold a history")
    func unknownIsUnconfirmed() {
        // Given
        let sut = TimeNetwork(nodeCount: 3, constraints: [
            TimeConstraint([.difference(from: 1, to: 2, most: Bound(-1))]),
            .unknown
        ])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .unconfirmed)
        #expect(sut.hasHistory)
    }
    
    @Test("a placement is found past a way whose placements meet only an unknown condition")
    func passesUnknown() {
        // Given
        let late = TimeConstraint(alternatives: [[.unknown], [.difference(from: 1, to: 0, most: Bound(-5))]])
        let sut = TimeNetwork(nodeCount: 2, constraints: [Self.apart, late])
        
        // When
        let (outcome, component) = (sut.outcome, sut.component(holding: 1))
        
        // Then
        #expect(outcome == .found)
        let range = component.network.certain?.placedRange(of: component.node)
        #expect(range == RealRange(least: DeltaRational(Rational(5)), most: DeltaRational(Rational(6))))
    }
    
    @Test("a way that leaves differences and links alone is found, though another holds an unknown condition")
    func linksBesideUnknown() {
        // Given
        let thirds = [(0, 1, 1, 2), (1, 2, 2, 3)].map { from, to, baseFrom, baseTo in
            TimeConstraint([.link(DifferenceLink(
                from: from,
                to: to,
                baseFrom: baseFrom,
                baseTo: baseTo,
                range: DistanceRange(least: Bound(0), most: Bound(0))
            ))])
        }
        let whole = TimeConstraint([
            .difference(from: 0, to: 3, most: Bound(1)),
            .difference(from: 3, to: 0, most: Bound(-1))
        ])
        let sut = TimeNetwork(nodeCount: 4, constraints: thirds + [whole, TimeConstraint(alternatives: [
            [.difference(from: 1, to: 2, most: Bound(5))],
            [.unknown]
        ])])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .found)
    }
    
    @Test("a way that leaves differences and links alone is found with no node dated, though another aligns one")
    func undatedLinksBesideAlignment() throws {
        // Given
        // Nodes 1 to 4 lie a third of an instant apart, and nothing dates them.
        let thirds = [1, 2].map { node in
            TimeConstraint([.link(DifferenceLink(
                from: node,
                to: node + 1,
                baseFrom: node + 1,
                baseTo: node + 2,
                range: DistanceRange(least: Bound(0), most: Bound(0))
            ))])
        }
        let whole = TimeConstraint([
            .difference(from: 1, to: 4, most: Bound(1)),
            .difference(from: 4, to: 1, most: Bound(-1))
        ])
        let grid = CalendarGrid(calendar: try TimeFixture().calendar(TimeFixture.calendar), tick: 1)
        let sut = TimeNetwork(nodeCount: 5, constraints: thirds + [whole, TimeConstraint(alternatives: [
            [.difference(from: 1, to: 2, most: Bound(5))],
            [.alignment(node: 2, origin: 1, Granularity(grid: grid, unit: .chain(level: 1)))]
        ])])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .found)
    }
    
    @Test("a search past unknown ways that runs out of visits names the limit")
    func passingUnknownStops() {
        // Given
        let late = TimeConstraint(alternatives: [[.unknown], [.difference(from: 1, to: 0, most: Bound(-6))]])
        let sut = TimeNetwork(nodeCount: 6, constraints: [Self.apart, late.or(Self.broken)])
        let limits = ResourceLimits([.visits: 3])
        
        // When
        let outcome = ResourceLimits.$current.withValue(limits) { sut.outcome }
        
        // Then
        #expect(outcome == .unconfirmed)
        #expect(limits.reached == [.visits])
    }
    
    @Test("a network no placement meets is left with none, though it holds an unknown condition")
    func unknownKeepsEmpty() {
        // Given
        let sut = TimeNetwork(nodeCount: 6, constraints: [Self.broken, .unknown])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .empty)
        #expect(!sut.hasHistory)
    }
    
    @Test("a choice between an unknown condition and an exact one is found under the exact one")
    func exactAlternativeFirst() {
        // Given
        let sut = TimeNetwork(nodeCount: 3, constraints: [
            TimeConstraint(alternatives: [[.unknown], [.difference(from: 1, to: 2, most: Bound(-1))]])
        ])
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .found)
    }
    
    @Test("a definition whose node no other constraint reads adds no solution")
    func unreadDefinition() throws {
        // Given
        let (table, definitions) = Self.definitions()
        _ = definitions.truth(of: Self.either)
        let sut = TimeNetwork(nodeCount: table.count, constraints: [Self.free] + definitions.constraints)
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1, 2]))
        
        // Then
        let read = try #require(
            TimeNetwork(nodeCount: table.count, constraints: [Self.free]).exhaustiveSolutions()?.found(over: [1, 2])
        )
        #expect(solutions.count == read.count)
    }
    
    @Test("a definition whose node a constraint reads true is searched as what it stands for")
    func readDefinition() throws {
        // Given
        let (table, definitions) = Self.definitions()
        let node = definitions.truth(of: Self.either)
        let sut = TimeNetwork(nodeCount: table.count, constraints: [Self.free, node] + definitions.constraints)
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1, 2]))
        
        // Then
        let read = try #require(
            TimeNetwork(nodeCount: table.count, constraints: [Self.free, Self.either])
                .exhaustiveSolutions()?
                .found(over: [1, 2])
        )
        #expect(solutions.count == read.count)
    }
    
    @Test("solutions that differ only in defined nodes are listed once")
    func definedNodesAlike() throws {
        // Given
        let (table, definitions) = Self.definitions()
        let first = definitions.truth(of: Self.either)
        let second = definitions.truth(of: Self.either)
        let read = first.or(second)
        let sut = TimeNetwork(nodeCount: table.count, constraints: [read] + definitions.constraints)
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1, 2]))
        
        // Then
        let stood = try #require(
            TimeNetwork(nodeCount: table.count, constraints: [Self.either]).exhaustiveSolutions()?.found(over: [1, 2])
        )
        #expect(solutions.count == stood.count)
    }
    
    @Test("a distance read past the solutions found is the one every solution gives", arguments: Self.seeds)
    func witnessedDistance(seed: UInt64) {
        // Given
        var state = seed
        func next(below limit: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            
            return Int(state >> 33) % limit
        }
        
        var constraints = (1..<5).map { node in
            TimeConstraint([
                .difference(from: 0, to: node, most: Bound(40)),
                .difference(from: node, to: 0, most: Bound(0))
            ])
        }
        for _ in 0..<5 {
            constraints.append(TimeConstraint(alternatives: (0..<2).map { _ in
                let from = 1 + next(below: 4)
                let to = 1 + (from + next(below: 3)) % 4
                
                let most = Bound(BigInteger(next(below: 21) - 10), isStrict: next(below: 2) == 0)
                
                return [.difference(from: from, to: to, most: most)]
            }))
        }
        let sut = TimeNetwork(nodeCount: 5, constraints: constraints)
        let pairs = [(1, 2), (2, 3), (1, 4), (3, 1)]
        let every = ResourceLimits()
        let few = ResourceLimits([.solutions: 1])
        
        // When
        let exhaustive = ResourceLimits.$current.withValue(every) {
            pairs.map { sut.solutions().distance(from: $0.0, to: $0.1) }
        }
        let witnessed = ResourceLimits.$current.withValue(few) {
            pairs.map { sut.solutions().distance(from: $0.0, to: $0.1) }
        }
        
        // Then
        #expect(witnessed == exhaustive)
        #expect(every.reached.isEmpty)
        #expect(few.reached.isEmpty)
    }
    
    @Test("A distance over a chain of many solutions is read exactly in few searches", .timeLimit(.minutes(1)))
    func halvedDistance() {
        // Given
        let links = 30
        let constraints = (1...links).flatMap { node in
            let width = 1 << (links - node)
            
            return [
                TimeConstraint([
                    .difference(from: node - 1, to: node, most: Bound(BigInteger(width))),
                    .difference(from: node, to: node - 1, most: Bound(0))
                ]),
                TimeConstraint(alternatives: [0, width].map { step in
                    [
                        .difference(from: node - 1, to: node, most: Bound(BigInteger(step))),
                        .difference(from: node, to: node - 1, most: Bound(BigInteger(-step)))
                    ]
                })
            ]
        }
        let sut = TimeNetwork(nodeCount: links + 1, constraints: constraints)
        let limits = ResourceLimits()
        
        // When
        let result = ResourceLimits.$current.withValue(limits) { sut.solutions().distance(from: 0, to: links) }
        
        // Then
        #expect(result == DistanceRange(least: Bound(0), most: Bound(BigInteger((1 << links) - 1))))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("A distance a search stops in keeps the ends drawn in before it")
    func drawnInDistance() {
        // Given
        let links = 16
        let budget = 3_000
        var constraints = (1...links).flatMap { node in
            let width = 1 << (links - node)
            
            return [
                TimeConstraint([.difference(from: node, to: node - 1, most: Bound(0))]),
                TimeConstraint(alternatives: [0, width].map { step in
                    [
                        .difference(from: node - 1, to: node, most: Bound(BigInteger(step))),
                        .difference(from: node, to: node - 1, most: Bound(BigInteger(-step)))
                    ]
                })
            ]
        }
        constraints.append(TimeConstraint(alternatives: [budget, budget - 1].map { most in
            [.difference(from: 0, to: links, most: Bound(BigInteger(most)))]
        }))
        let sut = TimeNetwork(nodeCount: links + 1, constraints: constraints)
        let limits = ResourceLimits([.visits: 3_000])
        
        // When
        let result = ResourceLimits.$current.withValue(limits) { sut.solutions().distance(from: 0, to: links) }
        
        // Then
        #expect(limits.reached == [.visits])
        #expect(result?.least == Bound(0))
        #expect(result?.most.map { !$0.isTighter(than: Bound(BigInteger(budget))) } == true)
    }
    
    @Test("A search branching on thousands of choices, each in the last, finds a placement", .timeLimit(.minutes(1)))
    func searchesDeepChoices() {
        // Given
        let count = 2_100
        // Node `node` lies one to two after node 0, or five to six with the next node at most 1000 after it, which
        // joins the nodes into one component.
        let choices = (1...count).map { node in
            let next: [TimeAtom] = node < count ? [.difference(from: node, to: node + 1, most: Bound(1_000))] : []
            
            return TimeConstraint(alternatives: [
                [.difference(from: node, to: 0, most: Bound(-1)), .difference(from: 0, to: node, most: Bound(2))],
                [.difference(from: node, to: 0, most: Bound(-5)), .difference(from: 0, to: node, most: Bound(6))] + next
            ])
        }
        let sut = TimeNetwork(nodeCount: count + 1, constraints: choices)
        
        // When
        let outcome = sut.outcome
        
        // Then
        #expect(outcome == .found)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Twice node 1 lies within the bounds: the link `(1 - 0) - (0 - 1)`.
    private static func doubled(least: Bound?, most: Bound?) -> TimeConstraint {
        TimeConstraint([.link(DifferenceLink(
            from: 0,
            to: 1,
            baseFrom: 1,
            baseTo: 0,
            range: DistanceRange(least: least, most: most)
        ))])
    }
    
    /// The network of the one component the constraints, over nodes 0 to 2, make.
    private static func component(of constraints: [TimeConstraint]) -> ComponentNetwork {
        let (fixed, choices) = ComponentNetwork.split(constraints)
        
        return ComponentNetwork(nodeCount: 3, fixed: fixed, choices: choices, defined: [])
    }
    
    /// A table of nodes 0 to 2, and definitions that number their nodes after them.
    private static func definitions() -> (table: PointTable, definitions: TruthDefinitions) {
        let table = PointTable()
        _ = (table.makeNode(), table.makeNode())
        
        return (table: table, definitions: TruthDefinitions(table: table))
    }
}
