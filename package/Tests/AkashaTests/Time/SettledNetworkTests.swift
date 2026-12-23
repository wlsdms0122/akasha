//
//  SettledNetworkTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How nodes aligned to lattices of one step are held apart: by a multiple of the step from one origin, and by the
/// origins' distance more where the origins lie a fixed distance apart; how a step carries bounds; and how far two
/// nodes lie apart over the placements.
@Suite("Settled Network Tests")
struct SettledNetworkTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two days from origins five hours apart lie five hours and a multiple of a day apart")
    func roundsAcrossFixedOrigins() throws {
        // Given
        let sut = SettledNetwork(count: 4)
        let atoms = try aligned(origin: [Bound(5), Bound(-5)])
        
        // When
        let close = sut.settled(atoms + [.difference(from: 2, to: 3, most: Bound(4))])
        let near = sut.settled(atoms + [.difference(from: 2, to: 3, most: Bound(10))])
        
        // Then
        #expect(close == nil)
        let distance = try #require(near).matrix.distance(from: 2, to: 3)
        #expect(distance.most == Bound(5))
    }
    
    @Test("two days from origins no fixed distance apart are not held apart by the lattice")
    func leavesMovingOrigins() throws {
        // Given
        let sut = SettledNetwork(count: 4)
        let atoms = try aligned(origin: [Bound(5), Bound(0)])
        
        // When
        let settled = sut.settled(atoms + [.difference(from: 2, to: 3, most: Bound(4))])
        
        // Then
        #expect(settled != nil)
    }
    
    @Test("a distance between two nodes is the range their placements reach, not the gaps between starts")
    func reachesDistanceAcrossStarts() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        let sut = try #require(SettledNetwork(count: 4).settled([
            .difference(from: 1, to: 0, most: Bound(-23, isStrict: true)),
            .difference(from: 0, to: 1, most: Bound(25, isStrict: true)),
            .alignment(node: 2, origin: 0, days),
            .difference(from: 1, to: 2, most: Bound(0)),
            .difference(from: 2, to: 1, most: Bound(24, isStrict: true)),
            .difference(from: 2, to: 3, most: Bound(48, isStrict: true)),
            .difference(from: 3, to: 2, most: Bound(-24)),
            .difference(from: 0, to: 3, most: Bound(50, isStrict: true))
        ]))
        
        // When
        let distance = sut.distance(from: 1, to: 3)
        
        // Then
        #expect(sut.matrix.distance(from: 1, to: 3).most == Bound(27, isStrict: true))
        #expect(distance == DistanceRange(least: Bound(0, isStrict: true), most: Bound(26, isStrict: true)))
    }
    
    @Test("a step bounds its argument by its image's bounds where the argument has none of its own")
    func carriesStepToUnboundedArgument() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        // Months of 31 days: January at 0 and March at 1416 of each year of 2160 hours.
        let months = Granularity(grid: grid, unit: .chain(level: 1), filter: GranuleFilter(leastChildren: 31))
        let atoms: [TimeAtom] = [
            .alignment(node: 1, origin: 0, months),
            .alignment(node: 2, origin: 0, months),
            .step(from: 1, to: 2, origin: 0, .next(months))
        ]
        let sut = SettledNetwork(count: 3)
        
        // When
        let later = sut.settled(atoms + [.difference(from: 2, to: 0, most: Bound(-1536))])
        let earlier = sut.settled(atoms + [.difference(from: 0, to: 2, most: Bound(1500))])
        
        // Then
        #expect(try #require(later).matrix.distance(from: 0, to: 1).least == Bound(1416))
        #expect(try #require(earlier).matrix.distance(from: 0, to: 1).most == Bound(0))
    }
    
    @Test("a distance through a link is its optimum over real placements: twice a node at most 5 is at most 3, strict")
    func readsFractionalOptimum() throws {
        // Given
        // Node 1 lies at least 0 after node 0, and twice it, `(1 - 0) - (0 - 1)`, at most 5.
        let doubled = DifferenceLink(
            from: 0,
            to: 1,
            baseFrom: 1,
            baseTo: 0,
            range: DistanceRange(least: nil, most: Bound(5))
        )
        let sut = try #require(SettledNetwork(count: 2).settled([
            .difference(from: 1, to: 0, most: Bound(0)),
            .link(doubled)
        ]))
        
        // When
        let distance = sut.distance(from: 0, to: 1)
        
        // Then
        #expect(sut.matrix.distance(from: 0, to: 1).most == Bound(5))
        #expect(distance == DistanceRange(least: Bound(0), most: Bound(3, isStrict: true)))
    }
    
    @Test("a distance is the furthest whole instant the network held past it still settles at, in random networks")
    func reachesAsSettling() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        var generator = SeededGenerator(seed: 7)
        let networks = (0..<60).compactMap { _ in
            let chain = (1..<7).flatMap { node in
                [(node, node + 1), (node + 1, node)].map { from, to in
                    let most = BigInteger(Int.random(in: 0...40, using: &generator))
                    
                    return TimeAtom.difference(from: from, to: to, most: Bound(most))
                }
            }
            let ends: [TimeAtom] = (1..<8).flatMap { node in
                [.difference(from: 0, to: node, most: Bound(120)), .difference(from: node, to: 0, most: Bound(0))]
            }
            
            return SettledNetwork(count: 8).settled(chain + ends + [2, 6].map { .alignment(node: $0, origin: 0, days) })
        }
        
        // When
        let distances = networks.map { sut in sut.distance(from: 1, to: 7).most }
        
        // Then
        let reached = networks.map { network in
            (-120...120).last { network.settled([.difference(from: 7, to: 1, most: Bound(BigInteger(-$0)))]) != nil }
        }
        #expect(networks.count > 20)
        #expect(zip(distances, reached).allSatisfy { $0 == $1.map { Bound(BigInteger($0)) } })
    }
    
    @Test("undated nodes have a placement exactly where one of them has one on some day of a period")
    func decidesUndatedNodes() throws {
        // Given
        var generator = SeededGenerator(seed: 11)
        let networks = try (0..<200).compactMap { _ in
            SettledNetwork(count: 5).settled(try undated(using: &generator))
        }
        
        // When
        let outcomes = networks.map { network in
            var sut = network
            sut.record()
            
            return sut.decidedOnStarts()
        }
        
        // Then
        // Years of 90 days and weeks repeat together after 630 days.
        let isPlaced = networks.map { network in
            (0..<630).contains { day in
                let start = BigInteger(day * 24)
                
                return network.settled([
                    .difference(from: 0, to: 1, most: Bound(start)),
                    .difference(from: 1, to: 0, most: Bound(-start))
                ]) != nil
            }
        }
        #expect(outcomes == isPlaced.map { $0 ? .found : .empty })
        #expect(isPlaced.filter { $0 }.count > 10)
        #expect(isPlaced.filter { !$0 }.count > 10)
    }
    
    @Test("undated groups before and after a dated node are placed to meet the bounds between them")
    func placesGroupsAroundDatedNode() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        let months = Granularity(grid: grid, unit: .chain(level: 1))
        // Node 1 starts a month a year or more on, node 2 a day more than 100 days after it, and node 3 a month two
        // years or more before node 0.
        let atoms: [TimeAtom] = [
            .alignment(node: 1, origin: 0, months),
            .difference(from: 1, to: 0, most: Bound(-2161)),
            .alignment(node: 2, origin: 0, days),
            .difference(from: 2, to: 1, most: Bound(-2400, isStrict: true)),
            .alignment(node: 3, origin: 0, months),
            .difference(from: 0, to: 3, most: Bound(-4320, isStrict: true))
        ]
        let sut = try #require(SettledNetwork(count: 4).settled(atoms))
        
        // When
        let placement = try #require(sut.periodicPlacement(isWhole: true))
        
        // Then
        #expect(placement.meets(atoms))
    }
    
    @Test("a node bounded on one side alone that no start fits is refused without naming a limit")
    func refusesHalfBoundedNodes() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let months = Granularity(grid: grid, unit: .chain(level: 1))
        let sut = SettledNetwork(count: 3)
        let limits = ResourceLimits()
        
        // When
        // Two month starts 30 days apart, where months last 31 and 28 days.
        let settled = ResourceLimits.$current.withValue(limits) {
            sut.settled([
                .difference(from: 1, to: 0, most: Bound(0)),
                .alignment(node: 1, origin: 0, months),
                .alignment(node: 2, origin: 0, months),
                .difference(from: 1, to: 2, most: Bound(720)),
                .difference(from: 2, to: 1, most: Bound(-720))
            ])
        }
        
        // Then
        #expect(settled == nil)
        #expect(limits.reached.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Nodes 1 to 4 on starts of days, weeks, months or months of 31 days, node 1 on days, each within some days of the
    /// one before it, and bounded from node 0 on neither side.
    private func undated(using generator: inout SeededGenerator) throws -> [TimeAtom] {
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        let others = [
            days,
            Granularity(grid: grid, unit: grid.unit(named: "week")),
            Granularity(grid: grid, unit: .chain(level: 1)),
            Granularity(grid: grid, unit: .chain(level: 1), filter: GranuleFilter(leastChildren: 31))
        ]
        var atoms: [TimeAtom] = [.alignment(node: 1, origin: 0, days)]
        for node in 2...4 {
            let least = Int.random(in: 0...35, using: &generator)
            let most = least + Int.random(in: 0...6, using: &generator)
            atoms += [
                .alignment(node: node, origin: 0, others[Int.random(in: 0..<others.count, using: &generator)]),
                .difference(from: node - 1, to: node, most: Bound(BigInteger(most * 24))),
                .difference(from: node, to: node - 1, most: Bound(BigInteger(-least * 24)))
            ]
        }
        
        return atoms
    }
    
    /// Node 1 lies after node 0 within the bounds `origin` gives, the most and the most back; node 3 is a day start
    /// from node 1, and node 2 one from node 0, at or before node 3.
    private func aligned(origin: [Bound]) throws -> [TimeAtom] {
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        
        return [
            .difference(from: 0, to: 1, most: origin[0]),
            .difference(from: 1, to: 0, most: origin[1]),
            .alignment(node: 2, origin: 0, days),
            .alignment(node: 3, origin: 1, days),
            .difference(from: 3, to: 2, most: Bound(0))
        ]
    }
}
