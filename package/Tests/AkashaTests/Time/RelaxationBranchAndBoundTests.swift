//
//  RelaxationBranchAndBoundTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a settled network of links and alignments or steps is decided on the granule starts by branch and bound over
/// its linear relaxation, and how far its nodes lie apart, against every placement on the starts listed one by one.
@Suite("Relaxation Branch And Bound Tests")
struct RelaxationBranchAndBoundTests {
    // MARK: - Property
    /// A calendar of years of 100 pairs of 2 ticks: its pairs start on every even instant, its ticks on every instant.
    private static let calendar = #"""
        {"type": "calendar", "id": "cal",
         "units": [{"name": "year"}, {"name": "pair", "per": 100}, {"name": "tick", "per": 2}]}
        """#
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("feasibility and distances match every placement on the starts of random systems, tightened fully or once")
    func matchesEnumeration() throws {
        // Given
        let granularities = try granularities()
        var generator = SeededGenerator(seed: 2026)
        let systems = (0..<300).map { _ in Self.system(over: granularities, using: &generator) }
        
        // When
        var misread: [String] = []
        var refuted = 0
        var branched = 0
        for limits in [ResourceLimits(), ResourceLimits([.tighteningRounds: 1])] {
            for (index, system) in systems.enumerated() {
                let sut = ResourceLimits.$current.withValue(limits) { Self.misreadings(of: system) }
                misread += sut.misread.map { "system \(index) under \(limits[.tighteningRounds]) rounds: \($0)" }
                refuted += sut.isRefutedOnStarts ? 1 : 0
                branched += sut.isBranched ? 1 : 0
            }
        }
        let feasible = systems.filter { !Self.placements(of: $0.atoms, steps: $0.steps).isEmpty }.count
        
        // Then
        #expect(misread.isEmpty, "\(misread.prefix(5))")
        #expect(feasible > 60 && feasible < 240, "\(feasible) of 300 feasible")
        #expect(refuted > 0, "\(refuted) refuted on the starts alone")
        #expect(branched > 10, "\(branched) with a model off the starts")
    }
    
    @Test("even nodes and a tick linked to half their sum and a half have no placement, though settling leaves them")
    func refutesParity() throws {
        // Given
        let granularities = try granularities()
        // (3 - 1) - (2 - 3) = 2 * node 3 - node 1 - node 2 = 1: the sum of two even instants is odd.
        let odd = DifferenceLink(
            from: 1,
            to: 3,
            baseFrom: 3,
            baseTo: 2,
            range: DistanceRange(least: Bound(1), most: Bound(1))
        )
        let atoms = Self.within(12, nodes: 3) + [
            .alignment(node: 1, origin: 0, granularities[1]),
            .alignment(node: 2, origin: 0, granularities[1]),
            .alignment(node: 3, origin: 0, granularities[0]),
            .link(odd)
        ]
        var sut = try #require(SettledNetwork(count: 4).settled(atoms))
        sut.record()
        
        // When
        let outcome = sut.decidedOnStarts()
        let searched = ComponentNetwork(nodeCount: 4, fixed: atoms, choices: [], defined: []).outcome
        
        // Then
        #expect(outcome == .empty)
        #expect(searched == .empty)
    }
    
    @Test("twice an even node less another is 1 with no bound above: the branches stop at their limit and are kept")
    func stopsUnbounded() throws {
        // Given
        let granularities = try granularities()
        // (1 - 0) - (2 - 1) = 2 * node 1 - node 2 = 1.
        let odd = DifferenceLink(
            from: 0,
            to: 1,
            baseFrom: 1,
            baseTo: 2,
            range: DistanceRange(least: Bound(1), most: Bound(1))
        )
        let atoms: [TimeAtom] = [
            .difference(from: 1, to: 0, most: Bound(0)),
            .difference(from: 2, to: 0, most: Bound(0)),
            .alignment(node: 1, origin: 0, granularities[1]),
            .alignment(node: 2, origin: 0, granularities[1]),
            .link(odd)
        ]
        let limits = ResourceLimits([.relaxationBranches: 16, .tighteningRounds: 64])
        
        // When
        let (outcome, hasHistory, searched) = try ResourceLimits.$current.withValue(limits) {
            var sut = try #require(SettledNetwork(count: 3).settled(atoms))
            sut.record()
            let network = ComponentNetwork(nodeCount: 3, fixed: atoms, choices: [], defined: [])
            
            return (sut.decidedOnStarts(), network.hasHistory, network.outcome)
        }
        
        // Then
        #expect(outcome == .stopped)
        #expect(hasHistory)
        #expect(searched == .unconfirmed)
        #expect(limits.reached.contains(.relaxationBranches))
    }
    
    @Test("a pair start and the next whose sum is 10 lie at 4 and 6, where the relaxation's model need not")
    func placesStep() throws {
        // Given
        let granularities = try granularities()
        // (1 - 0) - (0 - 2) = node 1 + node 2 = 10.
        let sum = DifferenceLink(
            from: 0,
            to: 1,
            baseFrom: 2,
            baseTo: 0,
            range: DistanceRange(least: Bound(10), most: Bound(10))
        )
        let atoms = Self.within(12, nodes: 1) + [
            .alignment(node: 1, origin: 0, granularities[1]),
            .step(from: 1, to: 2, origin: 0, .next(granularities[1])),
            .link(sum)
        ]
        let settled = try #require(SettledNetwork(count: 3).settled(atoms))
        var sut = settled
        sut.record()
        var relaxation = LinearRelaxation(of: settled, reading: [1, 2])
        let solved = relaxation.model()
        let model = try #require(solved)
        
        // When
        let outcome = sut.decidedOnStarts()
        let first = settled.distance(from: 0, to: 1)
        let gap = settled.distance(from: 1, to: 2)
        
        // Then
        #expect(model[2] != model[1].map { $0 + Rational(2) } || model[1] != Rational(4))
        #expect(outcome == .found)
        #expect(first == DistanceRange(least: Bound(4), most: Bound(4)))
        #expect(gap == DistanceRange(least: Bound(2), most: Bound(2)))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The ticks and the pairs of `calendar`.
    private func granularities() throws -> [Granularity] {
        let grid = CalendarGrid(calendar: try fixture.calendar(Self.calendar), tick: 1)
        
        return [Granularity(grid: grid, unit: .chain(level: 2)), Granularity(grid: grid, unit: .chain(level: 1))]
    }
    
    /// Nodes 1 to `nodes` at 0 to `most` after node 0.
    private static func within(_ most: Int, nodes: Int) -> [TimeAtom] {
        (1...nodes).flatMap { node -> [TimeAtom] in
            [
                .difference(from: node, to: 0, most: Bound(0)),
                .difference(from: 0, to: node, most: Bound(BigInteger(most)))
            ]
        }
    }
    
    /// A system on 2 or 3 nodes besides node 0, each on the ticks or the pairs and at 0 to 12: one to three
    /// differences and one or two links, each bounded by integers from -6 to 6, strict or not, a link held to one
    /// integer half the time; and three distances to read.
    private static func system(
        over granularities: [Granularity],
        using generator: inout SeededGenerator
    ) -> (steps: [Int], atoms: [TimeAtom], read: [(Int, Int)]) {
        let count = Int.random(in: 2...3, using: &generator)
        let kinds = (0..<count).map { _ in Int.random(in: 0...1, using: &generator) }
        let node = { (generator: inout SeededGenerator) in Int.random(in: 0...count, using: &generator) }
        let bound = { (generator: inout SeededGenerator) in
            Bound(BigInteger(Int.random(in: -6...6, using: &generator)), isStrict: Bool.random(using: &generator))
        }
        var atoms = within(12, nodes: count)
        atoms += kinds.enumerated().map { .alignment(node: $0.offset + 1, origin: 0, granularities[$0.element]) }
        for _ in 0..<Int.random(in: 1...3, using: &generator) {
            atoms.append(.difference(from: node(&generator), to: node(&generator), most: bound(&generator)))
        }
        for _ in 0..<Int.random(in: 1...2, using: &generator) {
            let sides = Int.random(in: 0...2, using: &generator)
            let least = bound(&generator)
            let isEqual = Bool.random(using: &generator)
            let top = isEqual ? least.value : BigInteger(Int.random(in: Int(least.value)...6, using: &generator))
            let most = isEqual ? Bound(top) : Bound(top, isStrict: Bool.random(using: &generator))
            atoms.append(.link(DifferenceLink(
                from: node(&generator),
                to: node(&generator),
                baseFrom: node(&generator),
                baseTo: node(&generator),
                range: DistanceRange(least: sides == 1 ? nil : least, most: sides == 2 ? nil : most)
            )))
        }
        let read = [(0, Int.random(in: 1...count, using: &generator))]
            + (0..<2).map { _ in (node(&generator), node(&generator)) }
        
        return (steps: kinds.map { $0 + 1 }, atoms: atoms, read: read)
    }
    
    /// How the system's settled network is misread against every placement on its starts: its outcome on the starts,
    /// and its distances where it has a placement; whether it is settled but refuted on the starts, and whether its
    /// relaxation's first model lies off them, so that it is split.
    private static func misreadings(
        of system: (steps: [Int], atoms: [TimeAtom], read: [(Int, Int)])
    ) -> (misread: [String], isRefutedOnStarts: Bool, isBranched: Bool) {
        let placements = placements(of: system.atoms, steps: system.steps)
        guard let settled = SettledNetwork(count: system.steps.count + 1).settled(system.atoms) else {
            let misread = placements.isEmpty ? [] : ["refuted by settling"]
            
            return (misread: misread, isRefutedOnStarts: false, isBranched: false)
        }
        
        var relaxation = LinearRelaxation(of: settled, reading: Array(1...system.steps.count))
        let model = relaxation.model() ?? [:]
        let isBranched = system.steps.enumerated().contains { node, step in
            let value = model[node + 1] ?? .zero
            
            return !value.isInteger || (value.floor.intValue ?? 0) % step != 0
        }
        var network = settled
        network.record()
        let outcome = network.decidedOnStarts()
        guard outcome == (placements.isEmpty ? .empty : .found) else {
            let misread = ["\(outcome), \(placements.count) placements"]
            
            return (misread: misread, isRefutedOnStarts: false, isBranched: isBranched)
        }
        
        var misread: [String] = []
        for (from, to) in system.read where !placements.isEmpty {
            let distances = placements.map { $0[to] - $0[from] }
            let expected = DistanceRange(
                least: distances.min().map { Bound(BigInteger($0)) },
                most: distances.max().map { Bound(BigInteger($0)) }
            )
            let distance = settled.distance(from: from, to: to)
            if distance != expected {
                misread.append("from \(from) to \(to): \(distance), not \(expected)")
            }
        }
        
        return (misread: misread, isRefutedOnStarts: outcome == .empty, isBranched: isBranched)
    }
    
    /// Every placement of node 0 at 0 and each other node on a multiple of its step from 0 to 12 that meets the
    /// differences and links of `atoms`.
    private static func placements(of atoms: [TimeAtom], steps: [Int]) -> [[Int]] {
        var placements: [[Int]] = [[0]]
        for step in steps {
            placements = placements.flatMap { placed in stride(from: 0, through: 12, by: step).map { placed + [$0] } }
        }
        
        return placements.filter { values in atoms.allSatisfy { meets($0, at: values) } }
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
