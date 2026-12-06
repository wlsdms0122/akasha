//
//  TruthChoiceGroundsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Truth Choice Grounds Tests")
struct TruthChoiceGroundsTests {
    // MARK: - Property
    /// The city falls on day 5 and the king dies at hour 12 of day 10; no record gives Oren a way of knowing either.
    private static let fall = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "oren", "kind": "person"}"#,
        TimeFixture.event("ev_fall", TimeFixture.day(5)),
        TimeFixture.event("ev_death", #""time": {"at": \#(Self.hour(10, 12))}"#)
    ]
    /// Kael feasts at the capital with others at hour 12 of day 15; Mara is no entry of the feast.
    private static let feast = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person"}"#,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        #"{"type": "entity", "id": "capital", "kind": "place"}"#,
        TimeFixture.event("ev_feast", #"""
            "time": {"at": \#(Self.hour(15, 12))}, "place": "capital", "others": true,
            "participants": [{"entity": "kael"}]
            """#)
    ]
    /// Mara is crowned queen on day 5; the audit is on day 1.
    private static let crown = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        TimeFixture.event("ev_audit", TimeFixture.day(1)),
        TimeFixture.event("ev_crown", #"""
            \#(TimeFixture.day(5)),
            "effects": [{"kind": "attribute", "entity": "mara", "key": "title", "value": "queen"}]
            """#)
    ]
    /// Mara calls the king "sire" from day 5 and serves him from day 6; the audit is on day 1.
    private static let court = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        #"{"type": "entity", "id": "king", "kind": "person"}"#,
        TimeFixture.event("ev_audit", TimeFixture.day(1)),
        TimeFixture.event("ev_court", #"""
            \#(TimeFixture.day(5)),
            "effects": [{"kind": "relation", "a": "mara", "relation": "calls", "b": "king", "value": "sire"}]
            """#),
        TimeFixture.event("ev_oath", #"""
            \#(TimeFixture.day(6)), "effects": [{"kind": "relation", "a": "mara", "relation": "serves", "b": "king"}]
            """#)
    ]
    /// Orin is at no recorded place on day 3, when the census is held; the world has a capital and a port.
    private static let census = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "orin", "kind": "person"}"#,
        #"{"type": "entity", "id": "capital", "kind": "place"}"#,
        #"{"type": "entity", "id": "port", "kind": "place"}"#,
        TimeFixture.event("ev_census", TimeFixture.day(3))
    ]
    /// Tom is born on day 1, leaves the world on day 3 and returns from that leaving on day 6; he ends at some time and
    /// is seen at some time, neither recorded. The end may be of either stage.
    private static let journey = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "tom", "kind": "person"}"#,
        TimeFixture.event("ev_birth", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "tom"}]"#),
        TimeFixture.event("ev_leave", #"""
            \#(TimeFixture.day(3)), "effects": [{"kind": "exists", "entity": "tom", "ends": true}]
            """#),
        TimeFixture.event("ev_return", #"""
            \#(TimeFixture.day(6)), "effects": [{"kind": "exists", "entity": "tom", "from": "ev_leave"}]
            """#),
        TimeFixture.event("ev_end", #""effects": [{"kind": "exists", "entity": "tom", "ends": true}]"#),
        TimeFixture.event("ev_sighting", "")
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("knowing through no recorded way is read as whether the entity came so and the range of when it did")
    func groundsComesAndCame() throws {
        // Given
        let world = try fixture.world(Self.fall)
        let input = #"""
            {"grounds": true, "items": [{"label": "knows", "proposition":
             {"knows": {"entity": "oren", "event": "ev_fall", "at": "ev_death"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["comes", "came"])
        
        // Then
        // Oren comes to know of the fall before the death where he knows of it then, and at it or after where not.
        let knows = #""entity": "oren", "knows": "ev_fall""#
        let window = #"{"earliest": \#(Self.hour(5, 0)), "latest": \#(Self.hour(10, 12))}"#
        let expected = try compact(#"""
            {"true": [{"of": {"came": {\#(knows)}}, "values": \#(window)},
                      {"of": {"comes": {\#(knows)}}, "values": [true]}],
             "false": [{"of": {"came": {\#(knows)}}, "values": {"earliest": \#(Self.hour(10, 12)), "latest": null}},
                       {"of": {"comes": {\#(knows)}}, "values": [false, true]}]}
            """#)
        #expect(grounds == [expected])
    }
    
    @Test("taking part in an event with others is read as whether the stage did and the range of when it was there")
    func groundsDidAndPresent() throws {
        // Given
        let world = try fixture.world(Self.feast)
        let input = #"""
            {"grounds": true, "items": [{"label": "at the feast", "proposition":
             {"did": {"entity": "mara", "event": "ev_feast"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["did", "present"])
        
        // Then
        let mara = #""entity": "mara", "event": "ev_feast", "stage": null"#
        let feast = #"{"earliest": \#(Self.hour(15, 12)), "latest": \#(Self.hour(15, 12))}"#
        let expected = try compact(#"""
            {"true": [{"of": {"did": {\#(mara)}}, "values": [true]},
                      {"of": {"present": {\#(mara)}}, "values": \#(feast)}],
             "false": [{"of": {"did": {\#(mara)}}, "values": [false]},
                       {"of": {"present": {\#(mara)}}, "values": null}]}
            """#)
        #expect(grounds == [expected])
    }
    
    @Test("a text proposition without truth is read as its value")
    func groundsText() throws {
        // Given
        let world = try fixture.world([TimeFixture.calendar])
        let input = #"{"grounds": true, "items": [{"label": "bell", "proposition": {"text": "the bell rang"}}]}"#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["text"])
        
        // Then
        let expected = try compact(#"""
            {"true": [{"of": {"text": "the bell rang"}, "values": [true]}],
             "false": [{"of": {"text": "the bell rang"}, "values": [false]}]}
            """#)
        #expect(grounds == [expected])
    }
    
    @Test("an attribute before its first change is read as the values the records give it, or none")
    func groundsInitial() throws {
        // Given
        let world = try fixture.world(Self.crown)
        let input = #"""
            {"grounds": true, "items": [{"label": "queen", "proposition": {"fluent":
             {"attribute": {"entity": "mara", "key": "title", "value": "queen"}}, "at": "ev_audit"}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["initial"])
        
        // Then
        let title = #"{"initial": {"attribute": {"entity": "mara", "key": "title"}}}"#
        let expected = try compact(#"""
            {"true": [{"of": \#(title), "values": ["queen"]}], "false": [{"of": \#(title), "values": [null]}]}
            """#)
        #expect(grounds == [expected])
    }
    
    @Test("a relation before its first change is read as a value the records give it, without one, or none of them")
    func groundsRelationInitial() throws {
        // Given
        let world = try fixture.world(Self.court)
        let input = #"""
            {"grounds": true, "items": [
             {"label": "sire", "proposition": {"fluent":
              {"relation": {"a": "mara", "relation": "calls", "b": "king", "value": "sire"}}, "at": "ev_audit"}},
             {"label": "serves", "proposition": {"fluent":
              {"relation": {"a": "mara", "relation": "serves", "b": "king"}}, "at": "ev_audit"}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["initial"])
        
        // Then
        let calls = #"{"initial": {"relation": {"a": "mara", "relation": "calls", "b": "king"}}}"#
        let serves = #"{"initial": {"relation": {"a": "mara", "relation": "serves", "b": "king"}}}"#
        let expected = try [
            compact(#"""
                {"true": [{"of": \#(calls), "values": [{"value": "sire"}]}],
                 "false": [{"of": \#(calls), "values": [false, true]}]}
                """#),
            compact(#"""
                {"true": [{"of": \#(serves), "values": [true]}], "false": [{"of": \#(serves), "values": [false]}]}
                """#)
        ]
        #expect(grounds == expected)
    }
    
    @Test("where no stay decides it, a position at an anchor is read as a place or somewhere no record names")
    func groundsPosition() throws {
        // Given
        let world = try fixture.world(Self.census)
        let input = #"""
            {"grounds": true, "items": [{"label": "at the port", "proposition":
             {"located": {"entity": "orin", "place": "port", "at": "ev_census"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["position"])
        
        // Then
        let position = #"""
            {"position": {"entity": "orin", "stage": null, "at": {"event": "ev_census", "point": "start"}}}
            """#
        let expected = try compact(#"""
            {"true": [{"of": \#(position), "values": ["port"]}],
             "false": [{"of": \#(position), "values": ["capital", null]}]}
            """#)
        #expect(grounds == [expected])
    }
    
    @Test("where more than one stage can be meant, a reference and a stop are read as the stage, by its start")
    func groundsMeansAndStop() throws {
        // Given
        let world = try fixture.world(Self.journey)
        let input = #"""
            {"grounds": true, "items": [
             {"label": "ends first", "proposition": {"precedes": {"a": "ev_end", "b": "ev_return"}}},
             {"label": "seen", "proposition": {"exists": {"entity": "tom", "at": "ev_sighting"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let grounds = try choices(of: fixture.answer(of: sut), among: ["referent", "stop"])
        
        // Then
        // An end before the return is of the first stage, or of the later one where the end is an instant at the
        // return; after it, of the later one. Seen outside both stages, Tom is out of world time: no stage is meant.
        let stop = #"{"stop": {"entity": "tom", "event": "ev_end"}}"#
        let referent = #"{"referent": {"entity": "tom", "at": {"event": "ev_sighting", "point": "start"}}}"#
        let expected = [
            try compact(#"""
                {"true": [{"of": \#(stop), "values": ["ev_birth", "ev_return"]}],
                 "false": [{"of": \#(stop), "values": ["ev_return"]}]}
                """#),
            try compact(#"""
                {"true": [{"of": \#(referent), "values": ["ev_birth", "ev_return"]}],
                 "false": [{"of": \#(referent), "values": []}]}
                """#)
        ]
        #expect(grounds == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The date of an hour of a day of month 1 of year 1.
    private static func hour(_ day: Int, _ hour: Int) -> String {
        #"{"year": 1, "month": 1, "day": \#(day), "hour": \#(hour)}"#
    }
    
    private func compact(_ text: String) throws -> String {
        JSONWriter(form: .compact).write(try JSONParser().parse(Array(text.utf8)))
    }
    
    /// For each item, its grounds with only the readings of things named among `names`, in the compact form.
    private func choices(of answer: String, among names: Set<String>) throws -> [String] {
        let writer = JSONWriter(form: .compact)
        guard
            case let .object(object) = try JSONParser().parse(Array(answer.utf8)),
            case let .array(items)? = object["items"]
        else {
            return []
        }
        
        return items.map { item in
            guard case let .object(item) = item, case let .object(grounds)? = item["grounds"] else { return "" }
            
            let sides = grounds.members.map { side in
                guard case let .array(readings) = side.value else { return side }
                
                let kept = readings.filter { reading in
                    guard
                        case let .object(reading) = reading,
                        case let .object(thing)? = reading["of"]
                    else {
                        return false
                    }
                    
                    return thing.members.contains { names.contains($0.name) }
                }
                
                return JSONMember(name: side.name, value: .array(kept))
            }
            
            return writer.write(.object(JSONObject(distinct: sides)))
        }
    }
}
