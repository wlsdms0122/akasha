//
//  PointProjectionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Where one node lies over the placements of a network. Each answer that leaves an instant undecided here leaves it
/// under any limit, so none names one.
@Suite("Point Projection Tests")
struct PointProjectionTests {
    // MARK: - Property
    /// Node 1 lies on one of the instants 1, 3, 5, 7 and 9.
    private static let scattered = TimeConstraint(alternatives: [1, 3, 5, 7, 9].map { within($0, $0) })
    /// Twice how far node 1 lies after node 0 is 5 to 9.
    private static let halves = TimeConstraint([.link(DifferenceLink(
        from: 0,
        to: 1,
        baseFrom: 1,
        baseTo: 0,
        range: DistanceRange(least: Bound(5), most: Bound(9))
    ))])
    private static let window = CellSet([DistanceRange(least: Bound(0), most: Bound(50))])
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each search decides one alternative, and the last that none is left",
          arguments: [
            ([scattered], [(1, 1), (3, 3), (5, 5), (7, 7), (9, 9)]),
            ([scattered, TimeConstraint(within(4, 8))], [(5, 5), (7, 7)]),
            ([TimeConstraint(alternatives: [within(0, 3), within(2, 6)])], [(0, 6)])
          ] as [([TimeConstraint], [(Int, Int)])])
    func decidesAlternatives(constraints: [TimeConstraint], stretches: [(Int, Int)]) {
        // Given
        let limits = ResourceLimits()
        let sut = projection(of: constraints)
        
        // When
        let answer = ResourceLimits.$current.withValue(limits) { sut.answer(within: Self.window) }
        
        // Then
        #expect(answer == FitAnswer(stretches: Self.set(stretches)))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("a node tied to a granule's start is read beside each start in turn")
    func readsBesideStarts() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        // Node 2 lies on a day's start, and node 1 one or two hours after it.
        let sut = projection(of: [
            TimeConstraint([.alignment(node: 2, origin: 0, days)]),
            TimeConstraint([
                .difference(from: 1, to: 2, most: Bound(-1)),
                .difference(from: 2, to: 1, most: Bound(2))
            ])
        ])
        
        // When
        let answer = sut.answer(within: Self.window)
        
        // Then
        #expect(answer == FitAnswer(stretches: Self.set([(1, 2), (25, 26), (49, 50)])))
    }
    
    @Test("a range that ends between two instants is sure from one to another, and undecided between those two alone")
    func leavesPartsUndecided() {
        // Given
        let limits = ResourceLimits()
        let sut = projection(of: [Self.halves])
        
        // When
        let answer = ResourceLimits.$current.withValue(limits) { sut.answer(within: Self.window) }
        
        // Then
        let parts = [2, 4].map { least in
            DistanceRange(least: Bound(least, isStrict: true), most: Bound(least + 1, isStrict: true))
        }
        #expect(answer == FitAnswer(stretches: Self.set([(3, 4)]), undecided: CellSet(parts)))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("an alternative that holds an unknown condition is undecided where no other puts the node")
    func leavesUnknownUndecided() {
        // Given
        let limits = ResourceLimits()
        let sut = projection(of: [TimeConstraint(alternatives: [[.unknown] + Self.within(1, 6), Self.within(5, 9)])])
        
        // When
        let answer = ResourceLimits.$current.withValue(limits) { sut.answer(within: Self.window) }
        
        // Then
        let early = CellSet([DistanceRange(least: Bound(1), most: Bound(5, isStrict: true))])
        #expect(answer == FitAnswer(stretches: Self.set([(5, 9)]), undecided: early))
        #expect(limits.reached.isEmpty)
    }
    
    @Test("other components leave the node nowhere where they have no placement, and undecided where none is known",
          arguments: [
            (TimeConstraint([.never]), FitAnswer(stretches: .empty)),
            (.unknown, FitAnswer(stretches: .empty, undecided: set([(5, 9)])))
          ])
    func readsOthers(other: TimeConstraint, expected: FitAnswer) {
        // Given
        let sut = projection(of: [TimeConstraint(Self.within(5, 9)), other])
        
        // When
        let answer = sut.answer(within: Self.window)
        
        // Then
        #expect(answer == expected)
    }
    
    @Test("a node no constraint reads lies anywhere")
    func readsFreeNode() {
        // Given
        let window = CellSet([DistanceRange(least: nil, most: nil)])
        let sut = projection(of: [])
        
        // When
        let answer = sut.answer(within: window)
        
        // Then
        #expect(answer == FitAnswer(stretches: window))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Node 1 lies from `least` to `most` after node 0.
    private static func within(_ least: Int, _ most: Int) -> [TimeAtom] {
        [
            .difference(from: 1, to: 0, most: Bound(BigInteger(-least))),
            .difference(from: 0, to: 1, most: Bound(BigInteger(most)))
        ]
    }
    
    private static func set(_ ranges: [(Int, Int)]) -> CellSet {
        CellSet(ranges.map { DistanceRange(least: Bound(BigInteger($0)), most: Bound(BigInteger($1))) })
    }
    
    private func projection(of constraints: [TimeConstraint]) -> PointProjection {
        PointProjection(of: TimeNetwork(nodeCount: 3, constraints: constraints), onto: 1)
    }
}
