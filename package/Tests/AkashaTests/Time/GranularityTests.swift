//
//  GranularityTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Granularity Tests")
struct GranularityTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a bound rounds to the starts of the unit's granules, past a start where it is strict")
    func roundsToStarts() throws {
        // Given
        let sut = Granularity(grid: try grid(), unit: .chain(level: 1))
        
        // When
        let floor = try sut.floor(800)
        let ceil = try sut.ceil(745)
        let onStart = try sut.ceil(744)
        let strictCeil = try sut.ceil(744, isStrict: true)
        let strictFloor = try sut.floor(744, isStrict: true)
        
        // Then
        #expect(floor == 744)
        #expect(ceil == 1416)
        #expect(onStart == 744)
        #expect(strictCeil == 1416)
        #expect(strictFloor == 0)
    }
    
    @Test("a filter admits only the granules holding a partial date's number")
    func roundsToAdmittedStarts() throws {
        // Given
        let sut = Granularity(grid: try grid(), unit: .chain(level: 1), filter: GranuleFilter(leastChildren: 31))
        
        // When
        let ceil = try sut.ceil(745)
        let floor = try sut.floor(1415)
        let next = try sut.next(1416)
        
        // Then
        #expect(ceil == 1416)
        #expect(floor == 0)
        #expect(next == 2160)
    }
    
    @Test("a cycle's starts lie its per granules apart from the one its start names")
    func roundsToCycleStarts() throws {
        // Given
        let sut = Granularity(grid: try grid(), unit: .cycle(level: 2, per: 7, startIndex: 0))
        
        // When
        let ceil = try sut.ceil(1)
        let floor = try sut.floor(-1)
        
        // Then
        #expect(ceil == 168)
        #expect(floor == -168)
        #expect(sut.lattice == Lattice(step: 168, phase: 0))
    }
    
    @Test("granules of one length form a lattice, and those that differ give their shortest and longest")
    func measuresGranules() throws {
        // Given
        let days = Granularity(grid: try grid(), unit: .chain(level: 2))
        let sut = Granularity(grid: try grid(), unit: .chain(level: 1))
        
        // When
        let lengths = try sut.lengths()
        
        // Then
        #expect(lengths == 672...744)
        #expect(sut.lattice == nil)
        #expect(days.lattice == Lattice(step: 24, phase: 0))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func grid() throws -> CalendarGrid {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        
        return grid
    }
}
