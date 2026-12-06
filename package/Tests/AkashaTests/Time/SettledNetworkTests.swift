//
//  SettledNetworkTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How nodes aligned to lattices of one step are held apart: by a multiple of the step from one origin, and by the
/// origins' distance more where the origins lie a fixed distance apart.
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
    
    // MARK: - Public
    // MARK: - Private
    /// Node 1 lies after node 0 within the bounds `origin` gives, the most and the most back; node 3 is a day start
    /// from node 1, and node 2 one from node 0, at or before node 3.
    private func aligned(origin: [Bound]) throws -> [TimeAtom] {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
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
