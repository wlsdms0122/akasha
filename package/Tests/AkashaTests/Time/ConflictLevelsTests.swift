//
//  ConflictLevelsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What a settled network and a search derive a conflict from, against every placement of random systems on their
/// ticks, listed one by one: the branches named leave no placement alone, and a search that passes over the others
/// finds every placement.
@Suite("Conflict Levels Tests")
struct ConflictLevelsTests {
    // MARK: - Property
    /// A calendar of one unit, a tick, that starts on every instant.
    private static let calendar = #"{"type": "calendar", "id": "cal", "units": [{"name": "tick"}]}"#
    /// The last instant a node may lie at.
    private static let last = 6
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the atoms a conflict is derived from leave no placement without the others")
    func explainsConflict() throws {
        // Given
        let ticks = try ticks()
        var generator = SeededGenerator(seed: 8)
        let systems = (0..<400).map { _ in
            (0..<8).map { _ in Self.atom(over: 4, using: &generator) }
        }
        
        // When
        var misread: [String] = []
        var conflicts = 0
        var parts = 0
        for (index, atoms) in systems.enumerated() {
            var sut = try #require(SettledNetwork(count: 5).settled(Self.within(ticks)))
            sut.record()
            let failed = atoms.indices.first { !sut.settle([atoms[$0]], derivedFrom: DecisionLevels($0)) }
            guard let failed else { continue }
            
            conflicts += 1
            let derived = atoms[...failed].indices.filter(sut.conflict.contains)
            parts += derived.count <= failed ? 1 : 0
            let isMet = Self.placements().contains { values in
                derived.allSatisfy { Self.meets(atoms[$0], at: values) }
            }
            if isMet {
                misread.append("system \(index): \(derived) of \(failed + 1)")
            }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(conflicts > 100, "\(conflicts) conflicts")
        #expect(parts > 50, "\(parts) derived from a part of the atoms")
    }
    
    @Test("the solutions a search finds hold the placements of random choices, and one is found where there is one")
    func findsEveryPlacement() throws {
        // Given
        let ticks = try ticks()
        var generator = SeededGenerator(seed: 80)
        let systems = (0..<200).map { _ in
            (0..<7).map { _ in
                (0..<Int.random(in: 2...3, using: &generator)).map { _ in
                    (0..<Int.random(in: 1...2, using: &generator)).map { _ in Self.atom(over: 4, using: &generator) }
                }
            }
        }
        
        // When
        var misread: [String] = []
        var empty = 0
        for (index, choices) in systems.enumerated() {
            let sut = ComponentNetwork(
                nodeCount: 5,
                fixed: Self.within(ticks),
                choices: choices.map { children in
                    SearchChoice(children.map { .all($0.map { .atom($0) }) }, isDefinition: false)
                },
                defined: []
            )
            let expected = Self.placements().filter { values in
                choices.allSatisfy { $0.contains { $0.allSatisfy { Self.meets($0, at: values) } } }
            }
            let limits = ResourceLimits([.solutions: 10_000, .visits: 1_000_000])
            let (outcome, solutions) = ResourceLimits.$current.withValue(limits) {
                (sut.outcome, sut.exhaustiveSolutions()?.found ?? [])
            }
            let held = Self.placements().filter { values in solutions.contains { Self.holds($0, values) } }
            empty += expected.isEmpty ? 1 : 0
            if outcome != (expected.isEmpty ? .empty : .found) || held != expected {
                misread.append("system \(index): \(outcome), \(held.count) of \(expected.count)")
            }
        }
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(empty > 20 && empty < 180, "\(empty) of 200 with no placement")
    }
    
    // MARK: - Public
    // MARK: - Private
    private func ticks() throws -> Granularity {
        Granularity(grid: CalendarGrid(calendar: try fixture.calendar(Self.calendar), tick: 1), unit: .chain(level: 0))
    }
    
    /// Nodes 1 to 4 on the ticks from 0 to `last`.
    private static func within(_ ticks: Granularity) -> [TimeAtom] {
        (1...4).flatMap { node -> [TimeAtom] in
            [
                .difference(from: node, to: 0, most: Bound(0)),
                .difference(from: 0, to: node, most: Bound(BigInteger(last))),
                .alignment(node: node, origin: 0, ticks)
            ]
        }
    }
    
    /// A difference, or one time in three a link, between any of nodes 0 to `count`.
    private static func atom(over count: Int, using generator: inout SeededGenerator) -> TimeAtom {
        let node = { (generator: inout SeededGenerator) in Int.random(in: 0...count, using: &generator) }
        guard Int.random(in: 0..<3, using: &generator) == 0 else {
            let most = BigInteger(Int.random(in: -5...3, using: &generator))
            let bound = Bound(most, isStrict: Bool.random(using: &generator))
            
            return .difference(from: node(&generator), to: node(&generator), most: bound)
        }
        
        let least = Int.random(in: -6...6, using: &generator)
        let most = least + Int.random(in: 0...2, using: &generator)
        
        return .link(DifferenceLink(
            from: node(&generator),
            to: node(&generator),
            baseFrom: node(&generator),
            baseTo: node(&generator),
            range: DistanceRange(least: Bound(BigInteger(least)), most: Bound(BigInteger(most)))
        ))
    }
    
    /// Every placement of node 0 at 0 and nodes 1 to 4 from 0 to `last`.
    private static func placements() -> [[Int]] {
        (1...4).reduce([[0]]) { placements, _ in placements.flatMap { placed in (0...last).map { placed + [$0] } } }
    }
    
    /// Whether the placement meets the bounds and the links of the network.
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
