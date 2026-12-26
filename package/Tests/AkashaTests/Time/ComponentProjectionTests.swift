//
//  ComponentProjectionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// A network projected onto the nodes added constraints read, against the whole network with them added.
@Suite("Component Projection Tests")
struct ComponentProjectionTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("constraints added to a projection leave a placement exactly where they leave one of the whole network")
    func decidesAsWhole() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        var generator = SeededGenerator(seed: 2026)
        let cases = (0..<400).map { _ in
            (records: Self.records(on: days, using: &generator), added: Self.added(using: &generator))
        }
        
        // When
        let outcomes = cases.map { records, added in
            let whole = TimeNetwork(nodeCount: 9, constraints: records)
            let sut = whole.projections
            
            return (whole: whole.adding(added).outcome, projected: whole.outcome(adding: added, by: sut))
        }
        
        // Then
        let found = outcomes.filter { $0.whole == .found }.count
        #expect(outcomes.allSatisfy { $0.whole == $0.projected })
        #expect(found > 80 && found < 320, "\(found) of 400 found")
    }
    
    @Test("what the bounds between the nodes of the network rule out leaves no placement of it")
    func rulesOutNoPlacement() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        var generator = SeededGenerator(seed: 2027)
        let cases = (0..<400).map { _ in
            (records: Self.records(on: days, using: &generator), added: Self.added(using: &generator))
        }
        
        // When
        let ruledOut = cases.map { records, added in
            let whole = TimeNetwork(nodeCount: 9, constraints: records)
            let sut = whole.bounds(by: whole.projections)
            
            return added.allSatisfy { ComponentNetwork.isAllowed($0.formula, in: sut) }
                ? nil
                : whole.adding(added).outcome
        }.compactMap { $0 }
        
        // Then
        #expect(ruledOut.allSatisfy { $0 == .empty })
        #expect(ruledOut.count > 20, "\(ruledOut.count) of 400 ruled out")
    }
    
    @Test("a projection holds node 0, the nodes choices and alignments read, and those asked for")
    func holdsReadNodes() throws {
        // Given
        let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
        let days = Granularity(grid: grid, unit: .chain(level: 2))
        let chain = (0..<6).map { TimeAtom.difference(from: $0, to: $0 + 1, most: Bound(5)) }
        let network = ComponentNetwork(
            nodeCount: 7,
            fixed: chain + [.alignment(node: 2, origin: 0, days)],
            choices: [],
            defined: []
        )
        let sut = try #require(ComponentProjection(of: network))
        
        // When
        let projected = sut.component(onto: [5, 2])
        
        // Then
        #expect(projected.nodes == [0, 2, 5])
        #expect(projected.component.network.root?.matrix.most(from: 1, to: 2) == Bound(15))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Nodes 1 to 8 within ten days in a chain of random differences, two of them day starts, and one choice.
    private static func records(on days: Granularity, using generator: inout SeededGenerator) -> [TimeConstraint] {
        var atoms: [TimeAtom] = []
        for node in 1..<9 {
            atoms.append(.difference(from: 0, to: node, most: Bound(240)))
            atoms.append(.difference(from: node, to: 0, most: Bound(0)))
        }
        for node in 1..<8 {
            atoms.append(difference(from: node, to: node + 1, within: 0...60, using: &generator))
            atoms.append(difference(from: node + 1, to: node, within: 0...60, using: &generator))
        }
        atoms.append(.alignment(node: 2, origin: 0, days))
        atoms.append(.alignment(node: 5, origin: 0, days))
        let choice = TimeConstraint(alternatives: [
            [difference(from: 3, to: 6, within: -20...40, using: &generator)],
            [difference(from: 6, to: 3, within: -20...40, using: &generator)]
        ])
        
        return [TimeConstraint(atoms), choice]
    }
    
    /// A difference and a choice between two, over nodes the records' choice and alignments do not all read.
    private static func added(using generator: inout SeededGenerator) -> [TimeConstraint] {
        [
            TimeConstraint([difference(from: 1, to: 8, within: -300...0, using: &generator)]),
            TimeConstraint(alternatives: [
                [difference(from: 4, to: 7, within: -120...0, using: &generator)],
                [difference(from: 8, to: 4, within: -120...0, using: &generator)]
            ])
        ]
    }
    
    private static func difference(
        from: Int,
        to: Int,
        within range: ClosedRange<Int>,
        using generator: inout SeededGenerator
    ) -> TimeAtom {
        let most = Int.random(in: range, using: &generator)
        
        return .difference(from: from, to: to, most: Bound(BigInteger(most), isStrict: Bool.random(using: &generator)))
    }
}
