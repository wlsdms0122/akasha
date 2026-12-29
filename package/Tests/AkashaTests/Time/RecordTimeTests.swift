//
//  RecordTimeTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What a record gives in one branch, beside what it gives in all of them.
@Suite("Record Time Tests")
struct RecordTimeTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("what a record gives in one branch holds what it reads in no branch by itself, closed or not")
    func givesWhatIsReadInBranch() {
        // Given
        let sut = RecordTime(
            id: "ev",
            constrainingValues: JSONObject(distinct: []),
            points: [],
            constraints: [
                BranchedConstraint(Self.isAtStart(1)),
                BranchedConstraint(Self.isAtStart(2), in: "br_a"),
                BranchedConstraint(Self.isAtStart(3), in: "br_b")
            ],
            closing: [BranchedConstraint(Self.isAtStart(4), in: "br_b")]
        )
        
        // When
        let read = ["br_a", "br_b"].map { sut.closed(in: $0) }
        
        // Then
        #expect(read == [[1, 2], [1, 3, 4]].map { $0.map(Self.isAtStart) })
        #expect(sut.branches == ["br_a", "br_b"])
        #expect(sut.closed.count == 4)
    }
    
    @Test("a statement of both branches is read in each, and where its event lies in none by itself")
    func readsRecordsInTheirBranches() throws {
        // Given
        let canon = try fixture.canon([
            TimeFixture.calendar,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            TimeFixture.event("ev_bell", TimeFixture.day(1)),
            #"{"type": "statement", "id": "st_song", "holds": {"text": "the bell is cracked"}}"#,
            #"{"type": "statement", "id": "st_sea", "branches": ["br_b"], "holds": {"text": "the sea is red"}}"#
        ])
        
        // When
        let sut = TimePhase(canon: canon).records
        
        // Then
        #expect(sut.map(\.id) == ["ev_bell", "st_sea", "st_song"])
        #expect(sut.map(\.branches) == [[], ["br_b"], ["br_a", "br_b"]])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func isAtStart(_ node: Int) -> TimeConstraint {
        TimeConstraint([.difference(from: 0, to: node, most: Bound(0))])
    }
}
