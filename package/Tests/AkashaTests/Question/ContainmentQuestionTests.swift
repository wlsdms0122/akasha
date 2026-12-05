//
//  ContainmentQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The questions that read containment (AKASHA-6, Questions) read it at the instant of the stay, the reference or the
/// trip, in the worlds of `ContainmentTests`.
@Suite("Containment Question Tests")
struct ContainmentQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("timeline of a kingdom picks the event in its city before the city is ceded and not the one after")
    func picksBeforeCession() throws {
        // Given
        let world = try fixture.world(ContainmentTests.city())
        let sut = TimelineQuestion(try fixture.input(#"{"place": "pl_kingdom_a"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        #expect(try truths(in: answer, list: "events", key: "id") == ["ev_fair": "true"])
    }
    
    @Test("timeline is open for an event whose time lets the cession fall before or after it")
    func picksStraddlingEvent() throws {
        // Given
        let world = try fixture.world(ContainmentTests.city() + [Self.market])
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
        let world = try fixture.world(ContainmentTests.city() + [Self.market])
        let during = #"{"at": \#(ContainmentTests.date(250))}"#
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
        let records = ContainmentTests.ship + [
            ContainmentTests.move("ev_walk", "pl_tree", to: "pl_plains", at: 100, days: 30),
            ContainmentTests.visit("ev_council", "elder", at: "pl_hollow", day: 105)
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
        let world = try fixture.world(ContainmentTests.ship)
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
        let world = try fixture.world(ContainmentTests.ship)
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
            \#(ContainmentTests.hour(450)), "place": "pl_kingdom_b", "participants": [{"entity": "oren"}]
            """#)
        let road = #"""
            {"type": "route", "id": "rt_road", "a": "pl_riverton", "b": "pl_kingdom_b", "travel": {"day": 400}}
            """#
        let ceded = try fixture.world(ContainmentTests.city() + [road, court])
        let kept = try fixture.world(ContainmentTests.city().filter { !$0.contains("ev_treaty") } + [road, court])
        
        let sut = fixture
        
        // When
        let answers = (ceded: sut.asked("open", "{}", in: ceded), kept: sut.asked("open", "{}", in: kept))
        
        // Then
        #expect(try ways(in: answers.ceded) == [])
        #expect(try ways(in: answers.kept) == [["pl_kingdom_b", "pl_riverton"]])
    }
    
    // MARK: - Public
    // MARK: - Private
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
