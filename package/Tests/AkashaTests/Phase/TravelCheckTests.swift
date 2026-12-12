//
//  TravelCheckTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The `travel` check over a ship that may lie anywhere during its voyage: pairs the bounds leave undecided are read
/// over the histories.
@Suite("Travel Check Tests")
struct TravelCheckTests {
    // MARK: - Property
    /// The ship in harbour A with its cabin, sailing to harbour B from day 10 for ten days, the isle in no place, and a
    /// route of thirty days from each harbour to the isle.
    private static let voyage = [
        TimeFixture.calendar,
        place("harbor_a", within: nil),
        place("harbor_b", within: nil),
        place("ship", within: "harbor_a"),
        place("cabin", within: "ship"),
        place("isle", within: nil),
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        route("rt_far_a", "harbor_a", "isle"),
        route("rt_far_b", "harbor_b", "isle"),
        TimeFixture.event(
            "ev_voyage",
            #"\#(hour(day: 10)), "duration": {"day": 10}, "#
                + #""effects": [{"kind": "location", "entity": "ship", "place": "harbor_b"}]"#
        )
    ]
    /// Mira in the cabin and on the isle on day 15 for a day each, which share an instant.
    private static let overlap = voyage + [
        visit("ev_cabin", at: "cabin", day: 15, duration: #", "duration": {"day": 1}"#),
        visit("ev_isle", at: "isle", day: 15, duration: #", "duration": {"day": 1}"#)
    ]
    /// Mira in the cabin on day 15 and on the isle on day 16, where the ship may lie in no place a route names.
    private static let unnamed = voyage + [
        visit("ev_cabin", at: "cabin", day: 15, duration: ""),
        visit("ev_isle", at: "isle", day: 16, duration: "")
    ]
    /// As `unnamed`, with a ferry of thirty days from the ship to the isle, which serves the trip in every history.
    private static let ferry = unnamed + [route("rt_ferry", "ship", "isle")]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a pair whose places' containment the bounds leave open is searched for a history in which it is fine",
          arguments: [(overlap, SearchOutcome.empty), (ferry, .empty), (unnamed, .found)])
    func searchesPair(records: [String], outcome: SearchOutcome) throws {
        // Given
        let phase = TimePhase(canon: try fixture.canon(records))
        let history = try phase.history()
        let sut = phase.supervaluation()
        let key = try #require(history.map.stages(meant: "mira", stage: nil, at: nil).first)
        let stays = history.stays.whereabouts(of: key, in: history.map)
        let pair = (first: stays[0], second: stays[1])
        
        // When
        let read = sut.outcome(ofPassing: pair, of: key, in: nil, adding: [])
        
        // Then
        #expect(read == outcome)
    }
    
    @Test("a pair the search finds failing in every history is refused with its travel time and route",
          arguments: [(overlap, 0, nil), (ferry, 720, "rt_far_a"), (unnamed, nil, nil)] as [([String], Int?, String?)])
    func refusesSearchedPair(records: [String], needed: Int?, route: String?) throws {
        // Given
        let phase = TimePhase(canon: try fixture.canon(records))
        let sut = TravelCheck(history: try phase.history(), supervaluation: phase.supervaluation)
        
        // When
        let reasons = sut.reasons()
        
        // Then
        let fields = reasons.map { reason in
            Dictionary(uniqueKeysWithValues: reason.fields.map { ($0.name, $0.value) })
        }
        #expect(fields.count == (needed == nil ? 0 : 1))
        if let needed {
            #expect(fields.first?["needed"] == JSONValue(needed))
            #expect(fields.first?["route"] == JSONValue(route))
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    private static func route(_ id: String, _ one: String, _ other: String) -> String {
        #"{"type": "route", "id": "\#(id)", "a": "\#(one)", "b": "\#(other)", "travel": {"day": 30}}"#
    }
    
    /// The `time` field placing an event in hour 0 of a day of month 1 of year 1.
    private static func hour(day: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day), "hour": 0}}"#
    }
    
    private static func visit(_ id: String, at place: String, day: Int, duration: String) -> String {
        let fields = #"\#(hour(day: day))\#(duration), "place": "\#(place)", "#
        
        return TimeFixture.event(id, fields + #""participants": [{"entity": "mira"}]"#)
    }
}
