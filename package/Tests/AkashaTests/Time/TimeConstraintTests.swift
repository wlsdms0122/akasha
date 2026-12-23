//
//  TimeConstraintTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Negating and combining constraints: kept as written, never multiplied out, and unknown where the atoms cannot
/// state the result.
@Suite("Time Constraint Tests")
struct TimeConstraintTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    /// Node 1 lies at most one before node 2, or node 2 at most one before node 1: a disjunction of two atoms.
    private static let either = TimeConstraint(alternatives: [
        [.difference(from: 1, to: 2, most: Bound(-1))],
        [.difference(from: 2, to: 1, most: Bound(-1))]
    ])
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a step in pieces is held as the disjunction of its pieces")
    func holdsPiecesAsDisjunction() throws {
        // Given
        let grid = try grid()
        let steps = [0...27, 28...30].map { run in
            GranuleStep.next(Granularity(
                grid: grid,
                unit: .chain(level: 3),
                runs: GranuleRuns(level: 2, period: 90, runs: [run])
            ))
        }
        let bound = TimeAtom.difference(from: 0, to: 1, most: Bound(5))
        let step = TimeAtom.step(from: 1, to: 2, origin: 0, .pieces(steps))
        let pieces = steps.map { TimeFormula.atom(.step(from: 1, to: 2, origin: 0, $0)) }
        
        // When
        let sut = TimeConstraint([bound, step])
        let alternatives = TimeConstraint(alternatives: [[bound], [step]])
        
        // Then
        #expect(sut.formula == .conjunction([.atom(bound), .disjunction(pieces)]))
        #expect(alternatives.formula == .disjunction([.atom(bound)] + pieces))
    }
    
    @Test("the negation of a granule's start is a condition the atoms cannot state")
    func alignmentNegationIsUnknown() throws {
        // Given
        let granularity = Granularity(grid: try grid(), unit: .chain(level: 1))
        let sut = TimeConstraint([.alignment(node: 1, origin: 0, granularity)])
        
        // When
        let negation = sut.negation()
        
        // Then
        #expect(isUnknown(negation))
    }
    
    @Test("the negation of a difference is exact")
    func differenceNegationIsExact() {
        // Given
        let sut = TimeConstraint([.difference(from: 1, to: 2, most: Bound(-1))])
        
        // When
        let negation = sut.negation()
        let unknown = negation.formula.atoms.filter(\.isUnknown)
        
        // Then
        #expect(negation.formula.atoms.count == 1)
        #expect(unknown.isEmpty)
        #expect(!negation.hasChoice)
    }
    
    @Test("a negation carries negation to the atoms and keeps one atom for each")
    func negationIsLinear() {
        // Given
        let sut = (1...20).reduce(TimeConstraint.always) { result, node in
            result.and(TimeConstraint(alternatives: [
                [.difference(from: node, to: node + 1, most: Bound(0))],
                [.difference(from: node + 1, to: node, most: Bound(-1))]
            ]))
        }
        
        // When
        let negation = sut.negation()
        
        // Then
        #expect(negation.formula.atoms.count == 40)
        #expect(negation.hasChoice)
    }
    
    @Test("a conjunction of disjunctions keeps each disjunction and multiplies none")
    func andKeepsDisjunctions() {
        // Given
        let sut = (0..<30).reduce(TimeConstraint.always) { result, _ in result.and(Self.either) }
        
        // When
        let atoms = sut.formula.atoms.count
        let conjuncts = sut.formula.conjuncts()
        
        // Then
        #expect(atoms == 60)
        #expect(conjuncts.atoms.isEmpty)
        #expect(conjuncts.disjunctions.count == 30)
    }
    
    @Test("a disjunction flattens nested disjunctions")
    func orFlattens() {
        // Given
        let sut = Self.either
        
        // When
        let either = sut.or(Self.either)
        
        // Then
        #expect(either.formula.conjuncts().disjunctions.map(\.count) == [4])
    }
    
    @Test("always and never are dropped or decide where they are met")
    func simplifiesAlwaysAndNever() {
        // Given
        let sut = Self.either
        
        // When
        let results = [
            sut.and(.always),
            sut.and(.never),
            sut.or(.always),
            sut.or(.never)
        ]
        
        // Then
        #expect(results.map(\.formula.atoms.count) == [2, 0, 0, 2])
        #expect(results.map(\.isNever) == [false, true, false, false])
        #expect(results.map(\.isAlways) == [false, false, true, false])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func isUnknown(_ constraint: TimeConstraint) -> Bool {
        guard case let .atom(atom) = constraint.formula else { return false }
        
        return atom.isUnknown
    }
    
    private func grid() throws -> CalendarGrid {
        CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1)
    }
}
