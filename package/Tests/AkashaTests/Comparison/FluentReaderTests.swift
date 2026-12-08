//
//  FluentReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How an impact's `fluent` reads the records a batch reaches.
@Suite("Fluent Reader Tests")
struct FluentReaderTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("knowing a public event is read at every event where the batch reaches the public event")
    func publicEventIsReadAtEveryEvent() throws {
        // Given
        let before = try CanonValidator().time(try fixture.canon(world(public: 2)))
        let after = try CanonValidator().time(try fixture.canon(world(public: 4)))
        let reached = RecordParts([before.canon, after.canon]).records(reaching: ["ev_p"])
        let sut = FluentReader(before: before, after: after, records: reached)
        
        // When
        let changes = sut.changes(in: [nil])
        
        // Then
        #expect(!changes.isEmpty)
        #expect(changes == FluentReader(before: before, after: after).changes(in: [nil]))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Mara at day 3, and a public event at `day` that names no one.
    private func world(public day: Int) -> [String] {
        [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            TimeFixture.event("ev_b", #"\#(TimeFixture.day(3)), "participants": [{"entity": "mara"}]"#),
            TimeFixture.event("ev_p", #"\#(TimeFixture.day(day)), "public": true"#)
        ]
    }
}
