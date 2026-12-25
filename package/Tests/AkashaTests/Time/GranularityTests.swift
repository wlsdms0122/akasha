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
        let floor = sut.floor(800)
        let ceil = sut.ceil(745)
        let onStart = sut.ceil(744)
        let strictCeil = sut.ceil(744, isStrict: true)
        let strictFloor = sut.floor(744, isStrict: true)
        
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
        let ceil = sut.ceil(745)
        let floor = sut.floor(1415)
        let next = sut.next(1416)
        
        // Then
        #expect(ceil == 1416)
        #expect(floor == 0)
        #expect(next == 2160)
    }
    
    @Test("the starts a filter admits lie up to the longest gap between them apart, across the end of a parent too")
    func givesSpacingOfAdmittedStarts() throws {
        // Given
        let grid = try grid()
        let sut = [nil, GranuleFilter(leastChildren: 31), GranuleFilter(leastChildren: 31, isNegated: true)].map {
            Granularity(grid: grid, unit: .chain(level: 1), filter: $0)
        }
        
        // When
        let spacings = sut.map { $0.spacing() }
        
        // Then
        #expect(spacings == [672...744, 744...1416, 2160...2160])
    }
    
    @Test("a cycle's starts lie its per granules apart from the one its start names")
    func roundsToCycleStarts() throws {
        // Given
        let sut = Granularity(grid: try grid(), unit: .cycle(level: 2, per: 7, startIndex: 0))
        
        // When
        let ceil = sut.ceil(1)
        let floor = sut.floor(-1)
        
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
        let lengths = sut.lengths()
        
        // Then
        #expect(lengths == 672...744)
        #expect(sut.lattice == nil)
        #expect(days.lattice == Lattice(step: 24, phase: 0))
    }
    
    @Test("a cycle's granules are as long as the stretches it reaches, whatever its unit's shortest and longest are")
    func measuresCycleGranules() throws {
        // Given
        let grid = try grid()
        let year = Granularity(grid: grid, unit: .cycle(level: 1, per: 3, startIndex: 1))
        let pair = Granularity(grid: grid, unit: .cycle(level: 1, per: 2, startIndex: 0))
        let sut = Granularity(grid: grid, unit: .cycle(level: 1, per: 6, startIndex: 2))
        
        // When
        let lengths = [year, pair, sut].map { $0.lengths() }
        
        // Then
        // Months of 31, 28 and 31 days: three in a row are a year, and two are 59 or 62 days.
        #expect(lengths == [2160...2160, 1416...1488, 4320...4320])
    }
    
    @Test("a filter searches one parent's granules, where an integer names how many parents there are")
    func searchesOneParent() throws {
        // Given
        let grid = try grid(TimeFixture.vast)
        let sut = Granularity(grid: grid, unit: .chain(level: 3), filter: GranuleFilter(leastChildren: 31))
        let none = Granularity(grid: grid, unit: .chain(level: 3), filter: GranuleFilter(leastChildren: 32))
        
        // When
        let ceil = sut.ceil(1)
        let floor = sut.floor(58)
        let missing = none.ceil(1)
        
        // Then
        #expect(ceil == 59)
        #expect(floor == 0)
        #expect(missing == nil)
    }
    
    @Test("runs admit the starts inside their granules alone")
    func roundsToStartsInsideRuns() throws {
        // Given
        let grid = try grid()
        let sut = Granularity(
            grid: grid,
            unit: .chain(level: 3),
            runs: GranuleRuns(level: 2, period: 90, runs: [28...30])
        )
        
        // When
        let ceil = sut.ceil(5)
        let inside = sut.ceil(700, isStrict: true)
        let next = sut.next(743)
        let floor = sut.floor(800)
        let previous = sut.previous(672)
        
        // Then
        #expect(ceil == 672)
        #expect(inside == 701)
        #expect(next == 2832)
        #expect(floor == 743)
        #expect(previous == -1417)
        #expect(sut.lattice == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func grid(_ text: String = TimeFixture.calendar) throws -> CalendarGrid {
        CalendarGrid(calendar: try fixture.calendar(text), tick: 1)
    }
}
