//
//  WhereaboutTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The instants a stay holds, and those near it.
@Suite("Whereabout Tests")
struct WhereaboutTests {
    // MARK: - Property
    /// Instants, and whether a stay from 10 to 20 holds each with a margin of 0, and with one of 5.
    private static let instants: [(instant: Int, isInside: Bool, isNear: Bool)] = [
        (instant: 4, isInside: false, isNear: false),
        (instant: 5, isInside: false, isNear: true),
        (instant: 10, isInside: true, isNear: true),
        (instant: 20, isInside: true, isNear: true),
        (instant: 25, isInside: false, isNear: true),
        (instant: 26, isInside: false, isNear: false)
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("with a margin a stay holds the instants up to that far before and after it", arguments: Self.instants)
    func holdsWithinMargin(instant: Int, isInside: Bool, isNear: Bool) {
        // Given
        let sut = Whereabout(
            lasting: StageKey(entity: "yard", start: nil),
            at: "town",
            given: nil,
            start: nil,
            from: 1,
            to: 2,
            isCut: nil
        )
        let placed = [Self.lies(1, at: 10), Self.lies(2, at: 20), Self.lies(3, at: instant)]
        
        // When
        let outcomes = [Bound(0), Bound(5)].map { margin in
            TimeNetwork(nodeCount: 4, constraints: placed + [sut.inside(3, margin: margin)]).outcome
        }
        
        // Then
        #expect(outcomes == [isInside, isNear].map { $0 ? .found : .empty })
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func lies(_ node: Int, at instant: Int) -> TimeConstraint {
        TimeConstraint([
            .difference(from: 0, to: node, most: Bound(BigInteger(instant))),
            .difference(from: node, to: 0, most: Bound(BigInteger(-instant)))
        ])
    }
}
