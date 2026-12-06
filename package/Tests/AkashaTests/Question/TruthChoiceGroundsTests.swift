//
//  TruthChoiceGroundsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Truth Choice Grounds Tests")
struct TruthChoiceGroundsTests {
    // MARK: - Property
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
