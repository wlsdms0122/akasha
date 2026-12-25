//
//  PeriodicUnionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Periodic Union Tests")
struct PeriodicUnionTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a part list's windows meeting a stretch are listed in order, those reaching in from earlier granules too")
    func listsPartWindows() throws {
        // Given
        let sut = PeriodicUnion(
            granularity: Granularity(grid: try grid(), unit: .chain(level: 2)),
            start: 0,
            count: 2,
            edges: .part(from: 21, to: 4, closing: Granularity(grid: try grid(), unit: .chain(level: 2)))
        )
        
        // When
        let windows = sut.windows(from: 24, to: 72)
        
        // Then
        #expect(windows.map { $0.start..<$0.end } == [21..<28, 45..<52, 69..<76])
    }
    
    @Test("the windows of a calendar starting past the node lie that far past it")
    func shiftsWindowsByTheStart() throws {
        // Given
        let sut = PeriodicUnion(
            granularity: Granularity(grid: try grid(), unit: .chain(level: 2)),
            start: 5,
            count: 2,
            edges: .part(from: 21, to: 4, closing: Granularity(grid: try grid(), unit: .chain(level: 2)))
        )
        
        // When
        let windows = sut.windows(from: 24, to: 72)
        
        // Then
        #expect(windows.map { $0.start..<$0.end } == [26..<33, 50..<57])
    }
    
    @Test("a part list of another calendar takes its first window starting in or after each granule")
    func listsCrossWindows() throws {
        // Given
        let grid = try grid()
        let sut = PeriodicUnion(
            granularity: Granularity(grid: grid, unit: .chain(level: 1)),
            start: 0,
            count: 1,
            edges: .cross(
                offset: 0,
                granularity: Granularity(grid: grid, unit: .chain(level: 2)),
                start: 5,
                from: 21,
                to: 4,
                closing: Granularity(grid: grid, unit: .chain(level: 2))
            )
        )
        
        // When
        let windows = sut.windows(from: 744, to: 1416)
        
        // Then
        #expect(windows.map { $0.start..<$0.end } == [746..<753])
        #expect(sut.granularities.count == 2)
    }
    
    @Test("a part of a cycle over months of different lengths runs from its month's start to the next one's")
    func listsWindowsOfUnevenCycle() throws {
        // Given
        // Two months of 31, 28 and 31 days each, the second of them from the hour 744, and the next of a later year.
        let grid = try grid()
        let pair = GridUnit.cycle(level: 1, per: 2, startIndex: 0)
        let sut = PeriodicUnion(
            granularity: Granularity(grid: grid, unit: pair.moved(by: 1)),
            start: 0,
            count: 1,
            edges: .part(from: 0, to: 0, closing: Granularity(grid: grid, unit: pair.moved(by: 2)))
        )
        
        // When
        let windows = sut.windows(from: 0, to: 4320)
        
        // Then
        #expect(windows.map { $0.start..<$0.end } == [744..<1416, 2160..<2904, 3576..<4320])
    }
    
    @Test("a stretch meets at most one window per shortest granule in it and those reaching in from before")
    func countsWindowsOverAStretch() throws {
        // Given
        let sut = PeriodicUnion(
            granularity: Granularity(grid: try grid(), unit: .chain(level: 2)),
            start: 0,
            count: 2,
            edges: .part(from: 21, to: 4, closing: Granularity(grid: try grid(), unit: .chain(level: 2)))
        )
        
        // When
        let count = sut.windowCount(over: 2160)
        
        // Then
        #expect(count == 93)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func grid() throws -> CalendarGrid {
        CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
    }
}
