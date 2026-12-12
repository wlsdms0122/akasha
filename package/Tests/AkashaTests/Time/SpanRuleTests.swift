//
//  SpanRuleTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What an event's place asks of a mover that holds it, a rule of the book over every position of the mover.
@Suite("Span Rule Tests")
struct SpanRuleTests {
    // MARK: - Property
    /// Harbor A gone on day 8, a ship in it that sails to harbor B from day 10 for ten days, a dinner in its cabin on
    /// day 12, and a look on day 12 that no event in the cabin holds.
    private static let records = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "pl_harbor_a", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_harbor_b", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_ship", "kind": "place", "within": "pl_harbor_a"}"#,
        #"{"type": "entity", "id": "pl_cabin", "kind": "place", "within": "pl_ship"}"#,
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        TimeFixture.event(
            "ev_sinks",
            #"\#(TimeFixture.day(8)), "effects": [{"kind": "exists", "entity": "pl_harbor_a", "ends": true}]"#
        ),
        TimeFixture.event(
            "ev_voyage",
            #"\#(TimeFixture.day(10)), "duration": {"day": 10}, "#
                + #""effects": [{"kind": "location", "entity": "pl_ship", "place": "pl_harbor_b"}]"#
        ),
        TimeFixture.event(
            "ev_dinner",
            #"\#(TimeFixture.day(12)), "place": "pl_cabin", "participants": [{"entity": "mira"}]"#
        ),
        TimeFixture.event("ev_look", TimeFixture.day(12))
    ]
    
    /// A proposition read after the records, and the truth it has.
    private static let readings: [(String, Truth)] = [
        (located("pl_ship", at: "ev_dinner"), .false),
        (located("pl_cabin", at: "ev_dinner"), .false),
        (located("mira", at: "ev_dinner"), .false),
        (located("pl_ship", at: "ev_look"), .open)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a span binds the position a question reads after it, and no position outside it", arguments: readings)
    func bindsLaterPosition(proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a span binds the position a record reads: a statement that puts the ship in the gone harbor refuses")
    func bindsRecordsPosition() throws {
        // Given
        let statement = TimeFixture.statement("st_dinner", Self.located("pl_ship", at: "ev_dinner"))
        let sut = TimePhase(canon: try fixture.canon(Self.records + [statement]))
        
        // When
        let refused = (try? sut.history()) == nil
        
        // Then
        #expect(refused)
        #expect((try? TimePhase(canon: try fixture.canon(Self.records)).history()) != nil)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// That `entity` lies in harbor A at the start of `event`.
    private static func located(_ entity: String, at event: String) -> String {
        #"{"located": {"entity": "\#(entity)", "place": "pl_harbor_a", "at": "\#(event)"}}"#
    }
}
