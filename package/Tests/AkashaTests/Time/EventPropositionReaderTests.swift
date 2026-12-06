//
//  EventPropositionReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The truth of `did` across the histories the records allow, of an event that lists all those present and of one
/// with `others`.
@Suite("Event Proposition Reader Tests")
struct EventPropositionReaderTests {
    // MARK: - Property
    /// Kael feasts at the inn at hour 12 of day 5 with others, and dines there again on day 6 alone. Orin keeps watch
    /// at the keep, three days from the inn, at the hour of the feast; Osric is born on day 10.
    private static let feast = [
        TimeFixture.calendar,
        entity("kael"),
        entity("mara"),
        entity("orin"),
        entity("osric"),
        #"{"type": "entity", "id": "inn", "kind": "place"}"#,
        #"{"type": "entity", "id": "keep", "kind": "place"}"#,
        #"{"type": "route", "id": "rt", "a": "inn", "b": "keep", "travel": {"day": 3}}"#,
        TimeFixture.event("ev_birth", #"\#(TimeFixture.day(10)), "effects": [{"kind": "exists", "entity": "osric"}]"#),
        TimeFixture.event("ev_feast", #"""
            \#(hour(5, 12)), "place": "inn", "others": true, "participants": [{"entity": "kael"}]
            """#),
        TimeFixture.event("ev_dinner", #"\#(hour(6, 12)), "place": "inn", "participants": [{"entity": "kael"}]"#),
        TimeFixture.event("ev_watch", #"\#(hour(5, 12)), "place": "keep", "participants": [{"entity": "orin"}]"#)
    ]
    
    /// Worlds, a proposition and its truth across their histories.
    private static let readings: [([String], String, Truth)] = [
        (feast, did("mara", event: "ev_feast"), .open),
        (feast, did("mara", event: "ev_feast", role: "guest"), .open),
        (feast, #"{"not": \#(did("mara", event: "ev_feast"))}"#, .open),
        // Osric is not yet born at the feast.
        (feast, did("osric", event: "ev_feast"), .false),
        (feast, #"{"did": {"entity": "osric", "stage": "ev_birth", "event": "ev_feast"}}"#, .false),
        // Orin is three days from the inn at the hour of the feast.
        (feast, did("orin", event: "ev_feast"), .false),
        // One listed is read by the entries alone.
        (feast, did("kael", event: "ev_feast"), .true),
        (feast, did("kael", event: "ev_feast", role: "host"), .false),
        // The dinner lists all those present.
        (feast, did("mara", event: "ev_dinner"), .false),
        (feast + [TimeFixture.statement("st", did("mara", event: "ev_feast"))], did("mara", event: "ev_feast"), .true),
        (feast + [TimeFixture.statement("st", did("mara", event: "ev_feast"))], located("inn"), .true),
        (
            feast + [TimeFixture.statement("st", did("mara", event: "ev_feast", role: "guest"))],
            did("mara", event: "ev_feast"),
            .true
        ),
        (
            feast + [TimeFixture.statement("st", #"{"not": \#(did("mara", event: "ev_feast"))}"#)],
            did("mara", event: "ev_feast", role: "guest"),
            .false
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("did is true, false or open across the histories the records allow", arguments: readings)
    func readsDid(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("who took part beyond the list of an event with others is one choice in every branch the event holds in")
    func sharesParticipationAcrossBranches() throws {
        // Given
        let records = Self.feast + [
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            #"""
            {"type": "statement", "id": "st", "holds": \#(Self.did("mara", event: "ev_feast")), "branches": ["br_a"]}
            """#
        ]
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(Self.did("mara", event: "ev_feast")), in: "br_b")
        
        // Then
        #expect(read == .true)
    }
    
    @Test("a statement that one who could not be there took part in an event with others leaves no history")
    func refusesAbsentParticipant() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.feast + [
            TimeFixture.statement("st", Self.did("orin", event: "ev_feast"))
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id).contains("st") == true)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func entity(_ id: String) -> String {
        #"{"type": "entity", "id": "\#(id)", "kind": "person"}"#
    }
    
    private static func did(_ entity: String, event: String, role: String? = nil) -> String {
        let named = role.map { #", "role": "\#($0)""# } ?? ""
        
        return #"{"did": {"entity": "\#(entity)", "event": "\#(event)"\#(named)}}"#
    }
    
    /// That Mara is at `place` at some instant of the hour of the feast.
    private static func located(_ place: String) -> String {
        #"""
        {"located": {"entity": "mara", "place": "\#(place)",
                     "at": {"at": {"year": 1, "month": 1, "day": 5, "hour": 12}}}}
        """#
    }
    
    /// The `time` field placing an event in an hour of a day of month 1 of year 1.
    private static func hour(_ day: Int, _ hour: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day), "hour": \#(hour)}}"#
    }
}
