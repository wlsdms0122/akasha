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
    private static let places = [
        #"{"type": "entity", "id": "inn", "kind": "place"}"#,
        #"{"type": "entity", "id": "keep", "kind": "place"}"#,
        #"{"type": "entity", "id": "city", "kind": "place"}"#,
        #"{"type": "entity", "id": "ship", "kind": "place"}"#
    ]
    /// Some entity knows a text at day 5, naming no record.
    private static let knowingByAnyone = #"""
        {"knows": {"that": {"text": "x", "truth": true}, "at": {"at": {"year": 1, "month": 1, "day": 5}}}}
        """#
    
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
    
    @Test("a calendar that starts at an event joins the event and the records dated by it")
    func movingCalendarJoinsDatedRecords() throws {
        // Given
        let dated = TimeFixture.event("ev_c", #""time": {"at": {"calendar": "lunar", "season": 1, "moon": 1}}"#)
        let canon = try fixture.canon(
            [TimeFixture.calendar, Self.lunar(start: #""ev_a""#), Self.kael, Self.mara, Self.first, Self.second, dated]
        )
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_c"])
        
        // Then
        #expect(reached == ["ev_a", "ev_c", "kael", "lunar"])
    }
    
    @Test("a calendar that starts at a date of a moving calendar moves with it")
    func calendarOnMovingCalendarMoves() throws {
        // Given
        let start = #"{"calendar": "lunar", "season": 2}"#
        let dated = TimeFixture.event("ev_c", #""time": {"at": {"calendar": "tidal", "season": 1}}"#)
        let canon = try fixture.canon([
            TimeFixture.calendar,
            Self.lunar(id: "tidal", start: start),
            Self.lunar(start: #""ev_a""#),
            Self.kael,
            Self.first,
            dated
        ])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_c"])
        
        // Then
        #expect(reached == ["ev_a", "ev_c", "kael", "lunar", "tidal"])
    }
    
    @Test("two calendars that start at dates of each other lie at no fixed instant")
    func calendarsStartingAtEachOtherMove() throws {
        // Given
        let dated = TimeFixture.event("ev_c", #""time": {"at": {"calendar": "tidal", "season": 1}}"#)
        let canon = try fixture.canon([
            TimeFixture.calendar,
            Self.lunar(id: "tidal", start: #"{"calendar": "lunar", "season": 1}"#),
            Self.lunar(start: #"{"calendar": "tidal", "season": 1}"#),
            Self.kael,
            Self.first,
            dated
        ])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_c"])
        
        // Then
        #expect(reached == ["ev_c", "lunar", "tidal"])
    }
    
    @Test("a calendar that starts at a fixed date joins no record")
    func fixedCalendarJoinsNothing() throws {
        // Given
        let dated = TimeFixture.event("ev_c", #""time": {"at": {"calendar": "lunar", "season": 1, "moon": 1}}"#)
        let canon = try fixture.canon(
            [TimeFixture.calendar, Self.lunar(start: #"{"year": 1}"#), Self.kael, Self.first, dated]
        )
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_c"])
        
        // Then
        #expect(reached == ["ev_c"])
    }
    
    @Test("an era joins the records dated by it, and no other record of its calendar")
    func eraJoinsDatedRecords() throws {
        // Given
        let eras = #""eras": [{"name": "reign", "start": {"after": "ev_a"}}]"#
        let dated = TimeFixture.event(
            "ev_c",
            #""time": {"at": {"calendar": "lunar", "era": "reign", "season": 1}}"#
        )
        let undated = TimeFixture.event("ev_d", #""time": {"at": {"calendar": "lunar", "season": 1}}"#)
        let lunar = Self.lunar(start: #"{"year": 1}, \#(eras)"#)
        let canon = try fixture.canon([TimeFixture.calendar, lunar, Self.kael, Self.first, dated, undated])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_c"])
        
        // Then
        #expect(reached == ["ev_a", "ev_c", "kael", "lunar"])
    }
    
    @Test("records holding one text without truth fall in one part")
    func sameTextJoins() throws {
        // Given
        let canon = try fixture.canon([
            TimeFixture.calendar,
            Self.kael,
            Self.mara,
            Self.first,
            Self.second,
            TimeFixture.statement("st_a", #"{"text": "the gate is open"}"#),
            TimeFixture.statement("st_b", #"{"not": {"text": "the gate is open"}}"#),
            TimeFixture.statement("st_c", #"{"text": "the gate is shut"}"#)
        ])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["st_a"])
        
        // Then
        #expect(reached == ["st_a", "st_b"])
    }
    
    @Test("an asserted knowing without an entity joins every entity")
    func assertedKnowingByAnyoneJoinsEntities() throws {
        // Given
        let knowing = TimeFixture.statement("st_k", Self.knowingByAnyone)
        let canon = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second, knowing])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["mara"])
        
        // Then
        #expect(reached == ["ev_a", "ev_b", "kael", "mara", "st_k"])
    }
    
    @Test("a claimed knowing without an entity is reached by every change and joins no part")
    func claimedKnowingByAnyoneIsAlwaysReached() throws {
        // Given
        let claiming = TimeFixture.event(
            "ev_c",
            #"""
            \#(TimeFixture.day(3)), "participants": [{"entity": "kael"}],
            "effects": [{"kind": "says", "entity": "kael", "that": \#(Self.knowingByAnyone)}]
            """#
        )
        let canon = try fixture.canon([TimeFixture.calendar, Self.kael, Self.mara, Self.first, Self.second, claiming])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["mara"])
        
        // Then
        #expect(reached == ["ev_b", "ev_c", "mara"])
    }
    
    @Test("a place with a stay of its own joins every route")
    func moverJoinsRoutes() throws {
        // Given
        let sailing = TimeFixture.event(
            "ev_s",
            #"\#(TimeFixture.day(1)), "place": "inn", "participants": [{"entity": "ship"}]"#
        )
        let route = #"{"type": "route", "id": "rt", "a": "keep", "b": "city", "travel": {"day": 1}}"#
        let canon = try fixture.canon([TimeFixture.calendar] + Self.places + [sailing, route])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_s"])
        
        // Then
        #expect(reached == ["city", "ev_s", "inn", "keep", "rt", "ship"])
    }
    
    @Test("a place a location effect moves joins every place")
    func movedPlaceJoinsPlaces() throws {
        // Given
        let moving = TimeFixture.event(
            "ev_m",
            #"\#(TimeFixture.day(1)), "effects": [{"kind": "location", "entity": "ship", "place": "inn"}]"#
        )
        let canon = try fixture.canon([TimeFixture.calendar] + Self.places + [moving])
        let sut = RecordParts([canon, canon])
        
        // When
        let reached = sut.records(reaching: ["ev_m"])
        
        // Then
        #expect(reached == ["city", "ev_m", "inn", "keep", "ship"])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A calendar of thirty-hour sols on the hours of `TimeFixture.calendar`, `start` the value of its field.
    private static func lunar(id: String = "lunar", start: String) -> String {
        #"""
        {"type": "calendar", "id": "\#(id)",
         "units": [{"name": "season"}, {"name": "moon", "per": 2}, {"name": "sol", "per": [10, 11]}],
         "base": {"calendar": "cal", "unit": "hour", "count": 30}, "start": \#(start)}
        """#
    }
}
