//
//  ClaimsQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("ClaimsQuestion Tests")
struct ClaimsQuestionTests {
    // MARK: - Property
    /// The events of a world with Mara, and those that give up the claim she believes in `ev_told`.
    private static let worlds: [(events: [String], stops: [String])] = [
        // A stop before the claim, and one after another, give nothing up.
        ([told(5), doubt("ev_a", 4), doubt("ev_b", 6), doubt("ev_c", 7)], ["ev_b"]),
        // Of two stops whose order is open, each is the first in some history.
        ([told(5), doubt("ev_a", 6), doubt("ev_b", 6)], ["ev_a", "ev_b"]),
        // The year 40 goes on in the year 10: the later Mara doubts first in the year 20.
        (
            crossing + [told(30, #", "stage": "ev_born""#), doubt("ev_a", 20, later), doubt("ev_b", 35, later)],
            ["ev_a"]
        ),
        ([told(5, lasts), doubt("ev_a", 9)], []),
        ([told(5, lasts), doubt("ev_a", 6), doubt("ev_b", 9)], ["ev_a"]),
        // Another start before the lapse keeps the claim past it, and one after it does not.
        ([told(5, lasts), told(6, id: "ev_again"), doubt("ev_a", 9)], ["ev_a"]),
        ([told(5, lasts), told(9, id: "ev_again"), doubt("ev_a", 11)], []),
        // The lapse of another start gives the claim up as well.
        ([told(5), told(6, lasts, id: "ev_again"), doubt("ev_a", 12)], [])
    ]
    private static let crossing = [
        change("ev_born", 1, #"{"kind": "exists", "entity": "mara"}"#),
        change("ev_leaves", 40, #"{"kind": "exists", "entity": "mara", "ends": true}"#),
        change("ev_lands", 10, #"{"kind": "exists", "entity": "mara", "from": "ev_leaves"}"#)
    ]
    private static let later = #", "stage": "ev_lands""#
    private static let lasts = #", "lasts": {"year": 2}"#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a claim is given up by each event that may stop it first in personal order, before a lapse does",
          arguments: Self.worlds)
    func namesStops(events: [String], stops: [String]) throws {
        // Given
        let entity = #"{"type": "entity", "id": "mara", "kind": "person"}"#
        let world = try fixture.world([TimeFixture.calendar, entity] + events)
        let sut = ClaimsQuestion(try fixture.input("{}", in: world))
        
        // When
        let answer = sut?.answers(in: [nil]).first?.first?.value
        
        // Then
        #expect(claim("ev_told/0", in: answer)?["stops"] == .array(stops.map { .string($0) }))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The entry of the claim `name` in the list of an answer.
    private func claim(_ name: String, in answer: JSONValue?) -> JSONObject? {
        guard case let .array(claims) = answer else { return nil }
        
        return claims.lazy.compactMap { claim -> JSONObject? in
            guard case let .object(object) = claim, object["claim"] == .string(name) else { return nil }
            
            return object
        }.first
    }
    
    private static func told(_ year: Int, _ more: String = "", id: String = "ev_told") -> String {
        change(id, year, #"{"kind": "believes", "entity": "mara", "that": {"text": "rain"}\#(more)}"#)
    }
    
    private static func doubt(_ id: String, _ year: Int, _ more: String = "") -> String {
        told(year, #", "ends": true\#(more)"#, id: id)
    }
    
    private static func change(_ id: String, _ year: Int, _ effect: String) -> String {
        TimeFixture.event(id, #""time": {"at": {"year": \#(year)}}, "effects": [\#(effect)]"#)
    }
}
