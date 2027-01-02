//
//  GroundReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The positions the grounds of an `open` item list for the place a `located` of it asks something to be in.
@Suite("Ground Reader Tests")
struct GroundReaderTests {
    // MARK: - Property
    private static let asked = #"""
        {"grounds": true, "items": [{"label": "a", "proposition":
            {"located": {"entity": "gate", "place": "yard", "at": {"event": "ev_now", "point": "start"}}}}]}
        """#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a yard left by a city that fell is nowhere in the gate that lies in it, however many houses are left")
    func leavesOutWhatThePlaceContains() throws {
        // Given
        let houses = (0..<8).map { "house_\($0)" }
        let world = try fixture.world(
            [TimeFixture.calendar, Self.place("city"), Self.place("land")]
                + (["gate", "yard"] + houses).map { Self.place($0, within: "city") }
                + [Self.fall(of: "city", day: 5), TimeFixture.event("ev_now", TimeFixture.day(12))]
        )
        let sut = TruthQuestion(try fixture.input(Self.asked, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let left = houses.map { #""\#($0)""# }.joined(separator: ", ")
        let expected = try fixture.expected(Self.answer(
            holding: [
                Self.position(of: "gate", in: #"\#(left), "yard""#),
                Self.position(of: "yard", in: #"\#(left), "land", null"#)
            ],
            failing: [
                Self.position(of: "gate", in: #"\#(left), "land", null"#),
                Self.position(of: "yard", in: #""gate", \#(left), "land", null"#)
            ]
        ))
        #expect(answer == expected)
    }
    
    @Test("a yard is nowhere in the gate one knows to lie in it, and may be where one does not know")
    func leavesOutWhatIsKnownToLieThere() throws {
        // Given
        let houses = (0..<8).map { "house_\($0)" }
        let now = #""time": {"at": {"year": 1, "month": 1, "day": 12, "hour": 0}}, "duration": {"hour": 0}"#
        let world = try fixture.world(
            [TimeFixture.calendar, #"{"type": "entity", "id": "ann", "kind": "person"}"#, Self.place("city")]
                + (["gate", "yard"] + houses).map { Self.place($0, within: "city") }
                + [Self.fall(of: "city", day: 5), TimeFixture.event("ev_now", now)]
        )
        let gate = #"{"located": {"entity": "gate", "place": "yard", "at": {"event": "ev_now", "point": "start"}}}"#
        let sut = TruthQuestion(try fixture.input(#"""
            {"grounds": true, "items": [{"label": "a", "proposition":
                {"knows": {"entity": "ann", "that": \#(gate), "at": {"event": "ev_now", "point": "start"}}}}]}
            """#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let left = houses.map { #""\#($0)""# }.joined(separator: ", ")
        let midnight = #"{"year": 1, "month": 1, "day": 12, "hour": 0}"#
        let coming = #"{"entity": "ann", "knows": \#(gate)}"#
        let expected = try fixture.expected(Self.answer(
            holding: [
                #"{"of": {"came": \#(coming)}, "values": {"earliest": \#(midnight), "latest": \#(midnight)}}"#,
                #"{"of": {"comes": \#(coming)}, "values": [true]}"#,
                Self.position(of: "gate", in: #"\#(left), "yard""#),
                Self.position(of: "yard", in: #"\#(left), null"#)
            ],
            failing: [
                #"{"of": {"came": \#(coming)}, "values": {"earliest": \#(midnight), "latest": null}}"#,
                #"{"of": {"comes": \#(coming)}, "values": [false, true]}"#,
                Self.position(of: "gate", in: #"\#(left), "yard", null"#),
                Self.position(of: "yard", in: #""gate", \#(left), null"#)
            ]
        ))
        #expect(answer == expected)
    }
    
    @Test("a yard in a city that stands has no position to list, as it lies in the city")
    func listsNoPositionAStayDecides() throws {
        // Given
        let world = try fixture.world([
            TimeFixture.calendar,
            Self.place("city"),
            Self.place("land"),
            Self.place("yard", within: "city"),
            Self.place("town"),
            Self.place("gate", within: "town"),
            Self.fall(of: "town", day: 5),
            TimeFixture.event("ev_now", TimeFixture.day(12)),
            Self.fall(of: "city", day: 20)
        ])
        let sut = TruthQuestion(try fixture.input(Self.asked, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(Self.answer(
            holding: [Self.position(of: "gate", in: #""yard""#)],
            failing: [Self.position(of: "gate", in: #""city", "land", null"#)]
        ))
        #expect(answer == expected)
    }
    
    @Test("a yard in a city that may stand lists the positions it has where the city is gone, and not the city")
    func listsPositionsOfHistoriesThatGiveOne() throws {
        // Given
        let world = try fixture.world([
            TimeFixture.calendar,
            Self.place("city"),
            Self.place("land"),
            Self.place("yard", within: "city"),
            Self.place("town"),
            Self.place("gate", within: "town"),
            Self.fall(of: "town", day: 5),
            Self.fall(of: "city", day: nil),
            TimeFixture.event("ev_now", TimeFixture.day(12))
        ])
        let sut = TruthQuestion(try fixture.input(Self.asked, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(Self.answer(
            holding: [Self.position(of: "gate", in: #""yard""#), Self.position(of: "yard", in: #""land", null"#)],
            failing: [
                Self.position(of: "gate", in: #""city", "land", null"#),
                Self.position(of: "yard", in: #""gate", "land", null"#)
            ]
        ))
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String? = nil) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// The end of the place on the day, at no recorded time where it is `nil`.
    private static func fall(of place: String, day: Int?) -> String {
        let end = #""effects": [{"kind": "exists", "entity": "\#(place)", "ends": true}]"#
        
        return TimeFixture.event("ev_\(place)", day.map { "\(TimeFixture.day($0)), \(end)" } ?? end)
    }
    
    private static func position(of entity: String, in places: String) -> String {
        let at = #"{"event": "ev_now", "point": "start"}"#
        
        return #"""
            {"of": {"position": {"entity": "\#(entity)", "stage": null, "at": \#(at)}}, "values": [\#(places)]}
            """#
    }
    
    private static func answer(holding: [String], failing: [String]) -> String {
        let grounds = #"""
            {"true": [\#(holding.joined(separator: ", "))], "false": [\#(failing.joined(separator: ", "))]}
            """#
        
        return #"{"items": [{"label": "a", "truth": "open", "grounds": \#(grounds)}]}"#
    }
}
