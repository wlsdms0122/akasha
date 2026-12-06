//
//  TimeConstraintTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Negating and combining constraints, where the atoms cannot state the result exactly.
@Suite("Time Constraint Tests")
struct TimeConstraintTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    /// Node 1 lies at most one before node 2, or node 2 at most one before node 1: two alternatives.
    private static let either = TimeConstraint(alternatives: [
        [.difference(from: 1, to: 2, most: Bound(-1))],
        [.difference(from: 2, to: 1, most: Bound(-1))]
    ])
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the negation of a granule's start is a condition the atoms cannot state")
    func alignmentNegationIsUnknown() throws {
        // Given
        let granularity = Granularity(grid: try grid(), unit: .chain(level: 1))
        let sut = TimeConstraint([.alignment(node: 1, origin: 0, granularity)])
        
        // When
        let negation = sut.negation()
        let isUnknown = negation.alternatives.first?.contains { $0.isUnknown } ?? false
        
        // Then
        #expect(negation.alternatives.count == 1)
        #expect(isUnknown)
    }
    
    @Test("the negation of a difference is exact")
    func differenceNegationIsExact() {
        // Given
        let sut = TimeConstraint([.difference(from: 1, to: 2, most: Bound(-1))])
        
        // When
        let negation = sut.negation()
        let isUnknown = negation.alternatives.first?.contains { $0.isUnknown } ?? true
        
        // Then
        #expect(negation.alternatives.count == 1)
        #expect(!isUnknown)
    }
    
    @Test("a negation past the limit of alternatives is unknown")
    func negationPastLimitIsUnknown() {
        // Given
        let sut = TimeConstraint([
            .difference(from: 1, to: 2, most: Bound(0)),
            .difference(from: 2, to: 1, most: Bound(0))
        ])
        
        // When
        let negation = ResourceLimits.$current.withValue(ResourceLimits([.alternatives: 1])) { sut.negation() }
        
        // Then
        #expect(isUnknown(negation))
    }
    
    @Test("a conjunction past the limit of alternatives is unknown")
    func andPastLimitIsUnknown() {
        // Given
        let sut = Self.either
        
        // When
        let both = ResourceLimits.$current.withValue(ResourceLimits([.alternatives: 3])) { sut.and(Self.either) }
        
        // Then
        #expect(isUnknown(both))
    }
    
    @Test("a disjunction past the limit of alternatives is unknown")
    func orPastLimitIsUnknown() {
        // Given
        let sut = Self.either
        
        // When
        let either = ResourceLimits.$current.withValue(ResourceLimits([.alternatives: 3])) { sut.or(Self.either) }
        
        // Then
        #expect(isUnknown(either))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func isUnknown(_ constraint: TimeConstraint) -> Bool {
        constraint.alternatives.count == 1
            && constraint.alternatives[0].count == 1
            && constraint.alternatives[0][0].isUnknown
    }
    
    private func grid() throws -> CalendarGrid {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        
        return grid
    }
}
