//
//  FoundNetworksTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How a search tells a network it has found from a new one: by the bounds between the nodes compared and the atoms
/// both round by.
@Suite("Found Networks Tests")
struct FoundNetworksTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a network with the same bounds is found only where it rounds by the same atoms")
    func comparesRoundedAtoms() throws {
        // Given
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        let pinned: [TimeAtom] = [
            .difference(from: 0, to: 1, most: Bound(0)),
            .difference(from: 1, to: 0, most: Bound(0))
        ]
        let aligned = try #require(SettledNetwork(count: 2).settled(pinned + [.alignment(node: 1, origin: 0, days)]))
        let free = try #require(SettledNetwork(count: 2).settled(pinned))
        var sut = FoundNetworks(start: nil)
        
        // When
        sut.append(aligned)
        
        // Then
        #expect(sut.contains(bounding: [0, 1], as: aligned))
        #expect(!sut.contains(bounding: [0, 1], as: free))
    }
    
    // MARK: - Public
    // MARK: - Private
}
