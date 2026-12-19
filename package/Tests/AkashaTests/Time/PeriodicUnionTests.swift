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
            edges: .part(from: 21, to: 4, isToFromEnd: true)
        )
        
        // When
        let windows = try sut.windows(from: 24, to: 72)
        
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
            edges: .part(from: 21, to: 4, isToFromEnd: true)
        )
        
        // When
        let windows = try sut.windows(from: 24, to: 72)
        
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
                isToFromEnd: true
            )
        )
        
        // When
        let windows = try sut.windows(from: 744, to: 1416)
        
        // Then
        #expect(windows.map { $0.start..<$0.end } == [746..<753])
        #expect(sut.granularities.count == 2)
    }
    
    @Test("a stretch meets at most one window per shortest granule in it and those reaching in from before")
    func countsWindowsOverAStretch() throws {
        // Given
        let sut = PeriodicUnion(
            granularity: Granularity(grid: try grid(), unit: .chain(level: 2)),
            start: 0,
            count: 2,
            edges: .part(from: 21, to: 4, isToFromEnd: true)
        )
        
        // When
        let count = try sut.windowCount(over: 2160)
        
        // Then
        #expect(count == 93)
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
