//
//  DefinitionSearchTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What a search finds of random systems that hold definitions beside nodes on granule starts, against every placement
/// listed one by one: definitions are left to their first child where the starts refute what is beside them.
@Suite("Definition Search Tests")
struct DefinitionSearchTests {
    /// Nodes 1 to 3 from 0 to `last`, each on a block or a tick, two of them tied by a link, under two choices whose
    /// children may read truth node 4 or 5, the definitions of those, and two definitions that order ranks 6 and 7 one
    /// way or the other, so that the condition beside one of the orders holds.
    private struct System {
        let isOnBlock: [Bool]
        let tie: TimeAtom
        let choices: [[(atom: TimeAtom, truth: Int?)]]
        /// By truth node, what it stands for; node 4 stands for node 5 too where `isNested`.
        let bodies: [Int: TimeAtom]
        let isNested: Bool
        let besideOrders: [TimeAtom]
    }
    
    // MARK: - Property
    /// A calendar of blocks of three ticks.
    private static let calendar =
        #"{"type": "calendar", "id": "cal", "units": [{"name": "block"}, {"name": "tick", "per": 3}]}"#
    /// The last instant a node may lie at.
    private static let last = 8
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a search over definitions beside granule starts finds every placement, and none where there is none")
    func findsEveryPlacement() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(Self.calendar), tick: 1)
        var generator = SeededGenerator(seed: 4242)
        let systems = (0..<1_000).map { _ in Self.system(using: &generator) }
        
        // When
        var misread: [String] = []
        var empty = 0
        for (index, system) in systems.enumerated() {
            let sut = Self.network(of: system, on: grid)
            let expected = Self.placements(of: system).filter { Self.isMet(system, at: $0) }
            let limits = ResourceLimits([.solutions: 10_000, .visits: 1_000_000])
            let (outcome, solutions) = ResourceLimits.$current.withValue(limits) {
                (sut.outcome, sut.exhaustiveSolutions()?.found ?? [])
            }
            let held = Self.placements(of: system).filter { values in
                solutions.contains { Self.holds($0, values) }
            }
            empty += expected.isEmpty ? 1 : 0
            if outcome != (expected.isEmpty ? .empty : .found) || held != expected {
                misread.append("system \(index): \(outcome), \(held.count) of \(expected.count)")
            }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(empty > 200 && empty < 800, "\(empty) of 1000 with no placement")
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func system(using generator: inout SeededGenerator) -> System {
        let gap = Bound(BigInteger(Int.random(in: -4...4, using: &generator)))
        let base = Int.random(in: 0...3, using: &generator)
        
        return System(
            isOnBlock: (1...3).map { _ in Int.random(in: 0..<3, using: &generator) > 0 },
            tie: .link(DifferenceLink(
                from: 1,
                to: 2,
                baseFrom: base,
                baseTo: 3,
                range: DistanceRange(least: gap, most: gap)
            )),
            choices: (0..<2).map { _ in
                (0..<2).map { _ in
                    (atom: atom(using: &generator), truth: [nil, 4, 5][Int.random(in: 0..<3, using: &generator)])
                }
            },
            bodies: [4: atom(using: &generator), 5: atom(using: &generator)],
            isNested: Bool.random(using: &generator),
            besideOrders: (0..<2).map { _ in atom(using: &generator) }
        )
    }
    
    /// A difference, or one time in three a link, between nodes 0 to 3.
    private static func atom(using generator: inout SeededGenerator) -> TimeAtom {
        let from = Int.random(in: 0...3, using: &generator)
        let to = (from + Int.random(in: 1...3, using: &generator)) % 4
        guard Int.random(in: 0..<3, using: &generator) == 0 else {
            return .difference(from: from, to: to, most: Bound(BigInteger(Int.random(in: -3...5, using: &generator))))
        }
        
        let least = Int.random(in: -6...4, using: &generator)
        let most = least + Int.random(in: 0...4, using: &generator)
        
        return .link(DifferenceLink(
            from: from,
            to: to,
            baseFrom: Int.random(in: 0...3, using: &generator),
            baseTo: Int.random(in: 0...3, using: &generator),
            range: DistanceRange(least: Bound(BigInteger(least)), most: Bound(BigInteger(most)))
        ))
    }
    
    private static func network(of system: System, on grid: CalendarGrid) -> ComponentNetwork {
        let truth = { (node: Int) in
            TimeFormula.atom(.difference(from: node, to: 0, most: Bound(0, isStrict: true)))
        }
        let within = (1...3).flatMap { node -> [TimeAtom] in
            let level = system.isOnBlock[node - 1] ? 0 : 1
            
            return [
                .difference(from: node, to: 0, most: Bound(0)),
                .difference(from: 0, to: node, most: Bound(BigInteger(last))),
                .alignment(node: node, origin: 0, Granularity(grid: grid, unit: .chain(level: level)))
            ]
        }
        let choices = system.choices.map { children in
            SearchChoice(
                children.map { child in .all([.atom(child.atom)] + (child.truth.map { [truth($0)] } ?? [])) },
                isDefinition: false
            )
        }
        let truths = [4, 5].map { node in
            SearchChoice(
                [
                    .atom(.difference(from: 0, to: node, most: Bound(0))),
                    .all(
                        (system.bodies[node].map { [.atom($0)] } ?? [])
                            + (node == 4 && system.isNested ? [truth(5)] : [])
                    )
                ],
                isDefinition: true
            )
        }
        let orders = zip([(7, 6), (6, 7)], system.besideOrders).map { order, beside in
            SearchChoice(
                [
                    .atom(.difference(from: order.0, to: order.1, most: Bound(0, isStrict: true))),
                    .atom(beside)
                ],
                isDefinition: true
            )
        }
        
        return ComponentNetwork(
            nodeCount: 8,
            fixed: within + [system.tie],
            choices: choices + truths + orders,
            defined: [4, 5, 6, 7]
        )
    }
    
    /// Every placement of node 0 at 0 and nodes 1 to 3 on their starts from 0 to `last`.
    private static func placements(of system: System) -> [[Int]] {
        system.isOnBlock.reduce([[0]]) { placements, isOnBlock in
            placements.flatMap { placed in stride(from: 0, through: last, by: isOnBlock ? 3 : 1).map { placed + [$0] } }
        }
    }
    
    /// Whether some values of the truth nodes meet the system at `values`.
    private static func isMet(_ system: System, at values: [Int]) -> Bool {
        guard meets(system.tie, at: values), system.besideOrders.contains(where: { meets($0, at: values) }) else {
            return false
        }
        
        return [[], [4], [5], [4, 5]].contains { (truths: Set<Int>) in
            truths.allSatisfy { node in system.bodies[node].map { meets($0, at: values) } ?? true }
                && (!system.isNested || !truths.contains(4) || truths.contains(5))
                && system.choices.allSatisfy { children in
                    children.contains { child in
                        meets(child.atom, at: values) && child.truth.map(truths.contains) ?? true
                    }
                }
        }
    }
    
    /// Whether the placement of nodes 0 to 3 meets the bounds and the links of the network.
    private static func holds(_ network: SettledNetwork, _ values: [Int]) -> Bool {
        let isWithin = values.indices.allSatisfy { from in
            values.indices.allSatisfy { to in
                network.matrix.most(from: from, to: to).map { isWithin(values[to] - values[from], most: $0) } ?? true
            }
        }
        
        return isWithin && network.links.allSatisfy { meets(.link($0), at: values) }
    }
    
    /// Whether a difference or a link holds at `values`; any other atom is taken as met.
    private static func meets(_ atom: TimeAtom, at values: [Int]) -> Bool {
        switch atom {
        case let .difference(from, to, most):
            return isWithin(values[to] - values[from], most: most)
            
        case let .link(link):
            let difference = values[link.to] - values[link.from] - (values[link.baseTo] - values[link.baseFrom])
            let isAboveLeast = link.range.least.map { isWithin(-difference, most: $0.negated) } ?? true
            
            return isAboveLeast && (link.range.most.map { isWithin(difference, most: $0) } ?? true)
            
        case .alignment, .step, .never, .unknown:
            return true
        }
    }
    
    private static func isWithin(_ difference: Int, most: Bound) -> Bool {
        let value = BigInteger(difference)
        
        return value < most.value || value == most.value && !most.isStrict
    }
}
