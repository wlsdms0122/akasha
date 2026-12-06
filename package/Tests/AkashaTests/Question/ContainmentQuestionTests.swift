//
//  ContainmentQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The `route` open question (AKASHA-6, Questions) reads containment at the instant of the trip, in a world of a ceded
/// city.
@Suite("Containment Question Tests")
struct ContainmentQuestionTests {
    // MARK: - Property
    /// The ship lies in harbor A, inside kingdom A, beside the dock, and holds a cabin; harbor B lies in kingdom B, and
    /// the strait between the harbors takes four days. The tree, with its hollow, lies in the forest of kingdom A,
    /// twenty days from the plains of kingdom B, and Riverton in kingdom A.
    private static let world = [TimeFixture.calendar] + [
        place("pl_world", within: nil),
        place("pl_kingdom_a", within: "pl_world"),
        place("pl_harbor_a", within: "pl_kingdom_a"),
        place("pl_dock", within: "pl_harbor_a"),
        place("pl_ship", within: "pl_harbor_a"),
        place("pl_cabin", within: "pl_ship"),
        place("pl_forest", within: "pl_kingdom_a"),
        place("pl_tree", within: "pl_forest"),
        place("pl_hollow", within: "pl_tree"),
        place("pl_riverton", within: "pl_kingdom_a"),
        place("pl_kingdom_b", within: "pl_world"),
        place("pl_harbor_b", within: "pl_kingdom_b"),
        place("pl_plains", within: "pl_kingdom_b"),
        place("pl_sea", within: "pl_world"),
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        #"{"type": "entity", "id": "elder", "kind": "person"}"#,
        #"{"type": "entity", "id": "oren", "kind": "person"}"#,
        #"{"type": "route", "id": "rt_strait", "a": "pl_harbor_a", "b": "pl_harbor_b", "travel": {"day": 4}}"#,
        #"{"type": "route", "id": "rt_trail", "a": "pl_forest", "b": "pl_plains", "travel": {"day": 20}}"#
    ]
    /// Riverton is ceded to kingdom B from day 300 to day 301, between Oren's fair on day 200 and census on day 400.
    private static let city = world + [
        move("ev_treaty", "pl_riverton", to: "pl_kingdom_b", at: 300, days: 1, way: "ceded by treaty"),
        visit("ev_fair", "oren", at: "pl_riverton", day: 200),
        visit("ev_census", "oren", at: "pl_riverton", day: 400)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("route leaves out a trip between a city and a kingdom the city is ceded to before the trip arrives")
    func skipsRouteNestedByMove() throws {
        // Given
        let court = TimeFixture.event("ev_court", #"""
            \#(Self.hour(450)), "place": "pl_kingdom_b", "participants": [{"entity": "oren"}]
            """#)
        let road = #"""
            {"type": "route", "id": "rt_road", "a": "pl_riverton", "b": "pl_kingdom_b", "travel": {"day": 400}}
            """#
        let ceded = try fixture.world(Self.city + [road, court])
        let kept = try fixture.world(Self.city.filter { !$0.contains("ev_treaty") } + [road, court])
        
        let sut = fixture
        
        // When
        let answers = (ceded: sut.asked("open", "{}", in: ceded), kept: sut.asked("open", "{}", in: kept))
        
        // Then
        #expect(try routeQuestions(in: answers.ceded) == [])
        #expect(try routeQuestions(in: answers.kept) == [["pl_kingdom_b", "pl_riverton"]])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// An event starting in hour 0 of `day` that moves `entity` to `place` and ends in the day granule `days` after,
    /// or within that hour.
    private static func move(
        _ id: String,
        _ entity: String,
        to place: String,
        at day: Int,
        days: Int? = nil,
        way: String? = nil
    ) -> String {
        let duration = days.map { #", "duration": {"day": \#($0)}"# } ?? ""
        let explained = way.map { #", "way": "\#($0)""# } ?? ""
        let effect = #"{"kind": "location", "entity": "\#(entity)", "place": "\#(place)"\#(explained)}"#
        
        return TimeFixture.event(id, #"\#(hour(day))\#(duration), "effects": [\#(effect)]"#)
    }
    
    /// An event within hour 0 of `day` at `place`, with `entity` taking part.
    private static func visit(_ id: String, _ entity: String, at place: String, day: Int) -> String {
        TimeFixture.event(id, #"\#(hour(day)), "place": "\#(place)", "participants": [{"entity": "\#(entity)"}]"#)
    }
    
    /// The `time` field placing an event in hour 0 of a day counted from day 1 of year 1.
    private static func hour(_ day: Int) -> String {
        #""time": {"at": \#(String(date(day).dropLast())), "hour": 0}}"#
    }
    
    /// Day `day` counted from day 1 of year 1, in years of months of 31, 28 and 31 days.
    private static func date(_ day: Int) -> String {
        let index = day - 1
        let inYear = index % 90
        let (month, inMonth) = inYear < 31 ? (1, inYear) : inYear < 59 ? (2, inYear - 31) : (3, inYear - 59)
        
        return #"{"year": \#(index / 90 + 1), "month": \#(month), "day": \#(inMonth + 1)}"#
    }
    
    /// The places of each `route` open question, in the answer's order.
    private func routeQuestions(in answer: String) throws -> [[String]] {
        try entries(in: answer, list: "questions").compactMap { entry in
            guard entry["kind"] == .string("route"), case let .array(places)? = entry["places"] else { return nil }
            
            return places.compactMap { place in
                guard case let .string(id) = place else { return nil }
                
                return id
            }
        }
    }
    
    private func entries(in answer: String, list: String) throws -> [JSONObject] {
        guard
            case let .object(object) = try JSONParser().parse(Array(answer.utf8)),
            case let .array(entries)? = object[list]
        else {
            return []
        }
        
        return entries.compactMap { entry in
            guard case let .object(object) = entry else { return nil }
            
            return object
        }
    }
}
