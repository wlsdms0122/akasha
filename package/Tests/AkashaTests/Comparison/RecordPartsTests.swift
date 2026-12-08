//
//  RecordPartsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How records fall into parts: the records joined by the ids they name, read in two worlds at once.
@Suite("Record Parts Tests")
struct RecordPartsTests {
    // MARK: - Property
    private static let kael = #"{"type": "entity", "id": "kael", "kind": "person"}"#
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let first = TimeFixture.event(
        "ev_a",
        #"\#(TimeFixture.day(1)), "participants": [{"entity": "kael"}]"#
    )
    private static let second = TimeFixture.event(
        "ev_b",
        #"\#(TimeFixture.day(2)), "participants": [{"entity": "mara"}]"#
    )
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a change reaches the records joined to it by the ids they name, and no other")
    func reachesItsPart() throws {
        // Given
        let canon = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_a"])
        
        // Then
        #expect(reached == ["ev_a", "kael"])
    }
    
    @Test("a change to a calendar reaches every record")
    func calendarReachesAll() throws {
        // Given
        let canon = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["cal"])
        
        // Then
        #expect(reached == nil)
    }
    
    @Test("a record of the world after that names two parts joins them in both worlds")
    func joinsAcrossWorlds() throws {
        // Given
        let before = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second])
        let meeting = TimeFixture.event(
            "ev_c",
            #"\#(TimeFixture.day(3)), "participants": [{"entity": "kael"}, {"entity": "mara"}]"#
        )
        let after = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second, meeting])
        let sut = RecordParts([before, after])
        
        // When
        let reached = sut.records(reaching: ["ev_b"])
        
        // Then
        #expect(reached == ["ev_a", "ev_b", "ev_c", "kael", "mara"])
    }
    
    @Test("a learning of events picked by time alone joins every event")
    func selectorByTimeJoinsEvents() throws {
        // Given
        let learning = TimeFixture.event(
            "ev_c",
            #"""
            \#(TimeFixture.day(3)), "participants": [{"entity": "kael"}],
            "effects": [{"kind": "learns", "entity": "kael", "of": {"during": {"at": {"year": 1}}}}]
            """#
        )
        let canon = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second, learning])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["mara"])
        
        // Then
        #expect(reached == ["ev_a", "ev_b", "ev_c", "kael", "mara"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
