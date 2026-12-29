//
//  RelaxedSearchTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// A search stopped over every record, retried over the records around the added constraints.
@Suite("Relaxed Search Tests")
struct RelaxedSearchTests {
    // MARK: - Property
    /// One record ties nodes 1 and 2 to node 0; another leaves node 3 before or after node 0, which its search
    /// branches on.
    private static let records = [
        record("near", [
            TimeConstraint([.difference(from: 0, to: 1, most: Bound(100))]),
            TimeConstraint([.difference(from: 1, to: 2, most: Bound(10))])
        ]),
        record("far", [
            TimeConstraint(alternatives: [
                [.difference(from: 0, to: 3, most: Bound(-1))],
                [.difference(from: 3, to: 0, most: Bound(-1))]
            ])
        ])
    ]
    /// A record that ties node 3 to node 2 through node 5, so that every record lies in one component.
    private static let tie = record("tie", [
        TimeConstraint([.difference(from: 2, to: 5, most: Bound(100)), .difference(from: 5, to: 3, most: Bound(100))])
    ])
    /// Three alternatives over nodes 1, 2 and a node of their own, each a cycle of three differences that no placement
    /// meets, though every two of its atoms may hold together.
    private static let broken = TimeConstraint(alternatives: [-5, -6, -7].map { most in
        [
            .difference(from: 2, to: 1, most: Bound(most)),
            .difference(from: 1, to: 4, most: Bound(most)),
            .difference(from: 4, to: 2, most: Bound(most))
        ]
    })
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a part of the records around the added constraints proves none left where the whole search stops")
    func decidesOverPart() {
        // Given
        let records = Self.records + [Self.tie]
        let whole = TimeNetwork(nodeCount: 6, constraints: records.flatMap(\.constraints))
        let sut = RelaxedSearch(nodeCount: 6, records: records)
        
        // When
        let outcomes = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) {
            (whole: whole.adding([Self.broken]).outcome, part: sut.outcome(adding: [nil: [Self.broken]]))
        }
        
        // Then
        #expect(outcomes.whole == .stopped)
        #expect(outcomes.part == .empty)
    }
    
    @Test("what the bounds or the search leaves no placement for is ruled out", arguments: [
        (1, 2, 11, true),
        (1, 2, 10, false),
        (0, 2, 111, true),
        (0, 2, 110, false),
        (0, 3, 0, false)
    ])
    func rulesOut(from: Int, to: Int, least: Int, expected: Bool) {
        // Given
        let sut = RelaxedSearch(nodeCount: 6, records: Self.records)
        
        // When
        let isRuledOut = sut.rulesOut([
            TimeConstraint([.difference(from: to, to: from, most: Bound(BigInteger(-least)))])
        ])
        
        // Then
        #expect(isRuledOut == expected)
    }
    
    @Test("what only the search leaves no placement for is ruled out")
    func rulesOutBySearch() {
        // Given
        let sut = RelaxedSearch(nodeCount: 6, records: Self.records)
        let isAtStart = TimeConstraint([
            .difference(from: 0, to: 3, most: Bound(0)),
            .difference(from: 3, to: 0, most: Bound(0))
        ])
        
        // When
        let isRuledOut = sut.rulesOut([isAtStart])
        
        // Then
        #expect(isRuledOut)
    }
    
    @Test("a placement found over a part proves nothing, so the search stays stopped")
    func staysStopped() {
        // Given
        let sut = RelaxedSearch(nodeCount: 4, records: Self.records)
        let added = TimeConstraint(alternatives: [
            [.difference(from: 1, to: 2, most: Bound(-1))],
            [.difference(from: 2, to: 1, most: Bound(-1))]
        ])
        
        // When
        let outcome = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) {
            sut.outcome(adding: [nil: [added]])
        }
        
        // Then
        #expect(outcome == .stopped)
    }
    
    @Test("the search over every record decides where it does not stop")
    func decidesOverWhole() {
        // Given
        let sut = RelaxedSearch(nodeCount: 4, records: Self.records)
        
        // When
        let outcomes = [sut.outcome(adding: [nil: [Self.broken]]), sut.outcome(adding: [:])]
        
        // Then
        #expect(outcomes == [.empty, .found])
    }
    
    @Test("what is added for a record is only in the parts with that record, and left out where it is not searched")
    func keepsAddedWithItsRecord() {
        // Given
        let sut = RelaxedSearch(nodeCount: 6, records: Self.records + [Self.tie])
        let near = TimeConstraint([.difference(from: 0, to: 3, most: Bound(5))])
        let none = TimeConstraint([.difference(from: 3, to: 3, most: Bound(-1))])
        
        // When
        let part = ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) {
            sut.outcome(adding: [nil: [Self.broken], "far": [near]])
        }
        let outcomes = ["far", "other"].map { sut.outcome(adding: [$0: [none]]) }
        
        // Then
        #expect(part == .empty)
        #expect(outcomes == [.empty, .found])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func record(_ id: String, _ constraints: [TimeConstraint]) -> RecordTime {
        RecordTime(
            id: id,
            constrainingValues: JSONObject(distinct: []),
            points: [],
            constraints: constraints.map { BranchedConstraint($0) }
        )
    }
}
