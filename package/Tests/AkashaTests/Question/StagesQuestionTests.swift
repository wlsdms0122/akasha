//
//  StagesQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Stages Question Tests")
struct StagesQuestionTests {
    // MARK: - Property
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("after a split each stage knows only what its own line learned, and the merge knows what both did")
    func readsKnowingAndPlaceOverLine() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "entity", "id": "inn", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            TimeFixture.event("ev_birth", TimeFixture.year(1) + #", "effects": [\#(Self.born)]"#),
            TimeFixture.event("ev_part", TimeFixture.year(10) + #", "effects": [\#(Self.stops("ev_birth"))]"#),
            TimeFixture.event("ev_north", TimeFixture.year(10) + #", "effects": [\#(Self.continues(["ev_part"]))]"#),
            TimeFixture.event("ev_south", TimeFixture.year(10) + #", "effects": [\#(Self.continues(["ev_part"]))]"#),
            TimeFixture.event("ev_secret", TimeFixture.year(11)),
            TimeFixture.event("ev_inn", Self.dayTwo(11) + #", "participants": [\#(Self.entry("ev_north", "inn"))]"#),
            TimeFixture.event("ev_keep", Self.dayTwo(11) + #", "participants": [\#(Self.entry("ev_south", "keep"))]"#),
            TimeFixture.event("ev_learn", TimeFixture.year(12) + #"""
                , "effects": [{"kind": "learns", "entity": "mara", "stage": "ev_north", "of": "ev_secret"}]
                """#),
            TimeFixture.event("ev_q", TimeFixture.year(14)),
            TimeFixture.event("ev_north_end", TimeFixture.year(15) + #", "effects": [\#(Self.stops("ev_north"))]"#),
            TimeFixture.event("ev_south_end", TimeFixture.year(15) + #", "effects": [\#(Self.stops("ev_south"))]"#),
            TimeFixture.event(
                "ev_merge",
                TimeFixture.year(16) + #", "effects": [\#(Self.continues(["ev_north_end", "ev_south_end"]))]"#
            ),
            TimeFixture.event("ev_r", TimeFixture.year(20))
        ]
        let world = try fixture.world(records)
        let input = #"""
            {"items": [
              {"label": "north", "proposition": {"knows": \#(Self.knowing("ev_north", at: "ev_q"))}},
              {"label": "south", "proposition": {"knows": \#(Self.knowing("ev_south", at: "ev_q"))}},
              {"label": "merge", "proposition": {"knows": \#(Self.knowing("ev_merge", at: "ev_r"))}},
              {"label": "either", "proposition": {"located": {"entity": "mara", "place": "inn", "at": "ev_inn"}}},
              {"label": "inn", "proposition":
                {"located": {"entity": "mara", "stage": "ev_north", "place": "inn", "at": "ev_inn"}}},
              {"label": "keep", "proposition":
                {"located": {"entity": "mara", "stage": "ev_south", "place": "keep", "at": "ev_keep"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "north", "truth": "true"}, {"label": "south", "truth": "open"},
                       {"label": "merge", "truth": "true"}, {"label": "either", "truth": "open"},
                       {"label": "inn", "truth": "true"}, {"label": "keep", "truth": "true"}]}
            """#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func continues(_ stops: [String]) -> String {
        let from = stops.map { #""\#($0)""# }.joined(separator: ", ")
        
        return #"{"kind": "exists", "entity": "mara", "from": [\#(from)]}"#
    }
    
    private static func stops(_ stage: String) -> String {
        #"{"kind": "exists", "entity": "mara", "ends": true, "stage": "\#(stage)"}"#
    }
    
    /// Mara's stage begun by `stage` knowing the secret at `event`.
    private static func knowing(_ stage: String, at event: String) -> String {
        #"{"entity": "mara", "stage": "\#(stage)", "event": "ev_secret", "at": "\#(event)"}"#
    }
    
    private static func entry(_ stage: String, _ place: String) -> String {
        #"{"entity": "mara", "stage": "\#(stage)", "place": "\#(place)"}"#
    }
    
    /// The `time` field placing an event at hour 0 of day 2 of a year.
    private static func dayTwo(_ year: Int) -> String {
        #""time": {"at": {"year": \#(year), "month": 1, "day": 2, "hour": 0}}"#
    }
}
