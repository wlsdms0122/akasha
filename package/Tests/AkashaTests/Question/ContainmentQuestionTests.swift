//
//  ContainmentQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The questions that read containment (AKASHA-6, Questions) read it at the instant of the stay, the reference or the
/// trip, in worlds of a ship, a walking tree and a ceded city.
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
    /// The ship sails to harbor B from day 10 to day 20; Mira dines in the cabin on day 12 and toasts there on day 22.
    private static let ship = world + [
        move("ev_voyage", "pl_ship", to: "pl_harbor_b", at: 10, days: 10),
        visit("ev_dinner", "mira", at: "pl_cabin", day: 12),
        visit("ev_toast", "mira", at: "pl_cabin", day: 22)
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
    @Test("timeline of a kingdom picks the event in its city before the city is ceded and not the one after")
    func picksBeforeCession() throws {
        // Given
        let world = try fixture.world(Self.city)
        let sut = TimelineQuestion(try fixture.input(#"{"place": "pl_kingdom_a"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        #expect(try truths(in: answer, list: "events", key: "id") == ["ev_fair": "true"])
    }
    
    @Test("timeline is open for an event whose time lets the cession fall before or after it")
    func picksStraddlingEvent() throws {
        // Given
        let world = try fixture.world(Self.city + [Self.market])
        let sut = (
            kingdomA: TimelineQuestion(try fixture.input(#"{"place": "pl_kingdom_a"}"#, in: world)),
            kingdomB: TimelineQuestion(try fixture.input(#"{"place": "pl_kingdom_b"}"#, in: world))
        )
        
        // When
        let answers = (kingdomA: try fixture.answer(of: sut.kingdomA), kingdomB: try fixture.answer(of: sut.kingdomB))
        
        // Then
        #expect(try truths(in: answers.kingdomA, list: "events", key: "id") == [
            "ev_fair": "true",
            "ev_market": "open"
        ])
        #expect(try truths(in: answers.kingdomB, list: "events", key: "id") == [
            "ev_census": "true",
            "ev_market": "open",
            "ev_treaty": "true"
        ])
    }
    
    @Test("timeline reads place and during together: an event neither picks in one history is left out")
    func picksPlaceAndDuringTogether() throws {
        // Given
        let world = try fixture.world(Self.city + [Self.market])
        let during = #"{"at": \#(Self.date(250))}"#
        let sut = (
            during: TimelineQuestion(try fixture.input(#"{"during": \#(during)}"#, in: world)),
            both: TimelineQuestion(try fixture.input(#"{"place": "pl_kingdom_b", "during": \#(during)}"#, in: world))
        )
        
        // When
        let answers = (during: try fixture.answer(of: sut.during), both: try fixture.answer(of: sut.both))
        
        // Then
        #expect(try truths(in: answers.during, list: "events", key: "id") == ["ev_market": "open"])
        #expect(try truths(in: answers.both, list: "events", key: "id") == [:])
    }
    
    @Test("timeline of a kingdom reads a dinner aboard a sailing ship and a council in a walking tree as open")
    func picksInsideMovingPlaces() throws {
        // Given
        let records = Self.ship + [
            Self.move("ev_walk", "pl_tree", to: "pl_plains", at: 100, days: 30),
            Self.visit("ev_council", "elder", at: "pl_hollow", day: 105)
        ]
        let world = try fixture.world(records)
        let sut = TimelineQuestion(try fixture.input(#"{"place": "pl_kingdom_a"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let read = try truths(in: answer, list: "events", key: "id")
        #expect(read["ev_dinner"] == "open")
        #expect(read["ev_council"] == "open")
    }
    
    @Test("where lists the places a ship between its stays may lie in as open, and not the one it cannot reach")
    func answersShipInTransit() throws {
        // Given
        let world = try fixture.world(Self.ship)
        let sut = WhereQuestion(try fixture.input(#"{"entity": "mira", "at": "ev_dinner"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let read = try truths(in: answer, list: "places", key: "place")
        #expect(read["pl_cabin"] == "true")
        #expect(read["pl_ship"] == "true")
        #expect(read["pl_harbor_a"] == "open")
        #expect(read["pl_kingdom_a"] == "open")
        #expect(read["pl_kingdom_b"] == "open")
        #expect(read["pl_harbor_b"] == nil)
        #expect(try stays(in: answer, of: "pl_harbor_a") == ["ev_dinner"])
    }
    
    @Test("the grounds of a stay in a ship between its stays read the ship's position")
    func groundsShipPosition() throws {
        // Given
        let world = try fixture.world(Self.ship)
        let input = #"""
            {"grounds": true, "items": [{"label": "in kingdom a", "proposition":
             {"located": {"entity": "mira", "place": "pl_kingdom_a", "at": "ev_dinner"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let positions = try positioned(in: answer)
        #expect(positions.true.contains("pl_ship"))
        #expect(positions.false.contains("pl_ship"))
    }
    
    @Test("way leaves out a trip between a city and a kingdom the city is ceded to before the trip arrives")
    func skipsWayNestedByMove() throws {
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
        #expect(try ways(in: answers.ceded) == [])
        #expect(try ways(in: answers.kept) == [["pl_kingdom_b", "pl_riverton"]])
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
    
    /// An hour at Riverton that starts some time after the fair and before the census, so before or after the cession.
    private static var market: String {
        TimeFixture.event("ev_market", #"""
            "time": [{"after": "ev_fair"}, {"before": "ev_census"}], "duration": {"hour": 1}, "place": "pl_riverton"
            """#)
    }
    
    /// By `key`, the truth of each entry of the answer's list `list`.
    private func truths(in answer: String, list: String, key: String) throws -> [String: String] {
        var truths: [String: String] = [:]
        for entry in try entries(in: answer, list: list) {
            guard case let .string(id)? = entry[key], case let .string(truth)? = entry["truth"] else { continue }
            
            truths[id] = truth
        }
        
        return truths
    }
    
    /// The events of the stays that may put the entity at `place`.
    private func stays(in answer: String, of place: String) throws -> [String] {
        let entry = try entries(in: answer, list: "places").first { $0["place"] == .string(place) }
        guard case let .array(stays)? = entry?["stays"] else { return [] }
        
        return stays.compactMap { stay in
            guard case let .string(event) = stay else { return nil }
            
            return event
        }
    }
    
    /// The entities whose `position` the grounds of the first item read, on each side.
    private func positioned(in answer: String) throws -> (true: Set<String>, false: Set<String>) {
        guard
            let item = try entries(in: answer, list: "items").first,
            case let .object(grounds)? = item["grounds"]
        else {
            return (true: [], false: [])
        }
        
        let sides = ["true", "false"].map { side -> Set<String> in
            guard case let .array(readings)? = grounds[side] else { return [] }
            
            return Set(readings.compactMap { reading in
                guard
                    case let .object(reading) = reading,
                    case let .object(thing)? = reading["of"],
                    case let .object(position)? = thing["position"],
                    case let .string(entity)? = position["entity"]
                else {
                    return nil
                }
                
                return entity
            })
        }
        
        return (true: sides[0], false: sides[1])
    }
    
    /// The places of each `way` open question, in the answer's order.
    private func ways(in answer: String) throws -> [[String]] {
        try entries(in: answer, list: "questions").compactMap { entry in
            guard entry["kind"] == .string("way"), case let .array(places)? = entry["places"] else { return nil }
            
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
