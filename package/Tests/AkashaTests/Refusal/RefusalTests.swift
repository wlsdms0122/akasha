//
//  RefusalTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Refusal Tests")
struct RefusalTests {
    // MARK: - Property
    private let writer = JSONWriter(form: .compact)
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a locked refusal writes the shape phase and every field of its reason, null where it has none")
    func writesLockedRefusal() {
        // Given
        let reasons = [ShapeReason(file: "", field: nil, problem: .locked)]
        
        // When
        let sut = Refusal.shape(PhaseRefusal(reasons: reasons))
        
        // Then
        #expect(writer.write(sut.json) == """
            {"refused":{"phase":"shape","reasons":[{"field":null,"file":"","id":null,"op":null,"problem":"locked"}]}}
            """)
    }
    
    @Test("a reference refusal writes its reasons ordered by id, field, target and problem")
    func writesReferenceRefusal() {
        // Given
        let reasons = [
            ReferenceReason(id: "b", field: "/at", target: "x", problem: .absent),
            ReferenceReason(id: "a", field: "/participants/0/entity", target: "y", problem: .mismatch),
            ReferenceReason(id: "a", field: "/at", target: "z", problem: .absent)
        ]
        
        // When
        let sut = Refusal.reference(PhaseRefusal(reasons: reasons))
        
        // Then
        #expect(writer.write(sut.json) == """
            {"refused":{"phase":"reference","reasons":[{"field":"/at","id":"a","problem":"absent","target":"z"},\
            {"field":"/participants/0/entity","id":"a","problem":"mismatch","target":"y"},\
            {"field":"/at","id":"b","problem":"absent","target":"x"}]}}
            """)
    }
    
    @Test("a time refusal writes each record's constraining values and its points in order, with their allowed ranges")
    func writesTimeRefusal() throws {
        // Given
        let date = try #require(JSONObject(members: [JSONMember(name: "year", value: JSONValue(3))]))
        let unbounded = TimeRange(earliest: nil, latest: nil)
        let time = JSONMember(name: "/time", value: try parser.parse(#"{"after": "d"}"#))
        let constraints = try #require(JSONObject(members: [time]))
        let reasons = [
            TimeReason(
                id: "e",
                constraints: constraints,
                points: [
                    PointRange(point: .entry("e", index: 1, .start), allows: unbounded),
                    PointRange(point: .event("e", .end), allows: TimeRange(earliest: date, latest: nil)),
                    PointRange(point: .entry("e", index: 0, .end), allows: unbounded),
                    PointRange(point: .event("e", .start), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "c",
                constraints: constraints,
                points: [
                    PointRange(point: .calendar("c", era: "b"), allows: unbounded),
                    PointRange(point: .calendar("c", era: nil), allows: unbounded),
                    PointRange(point: .calendar("c", era: "a"), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "r",
                constraints: constraints,
                points: [PointRange(point: .recurrence("r"), allows: unbounded)]
            )
        ]
        
        // When
        let sut = Refusal.time(PhaseRefusal(reasons: reasons))
        
        // Then
        let range = #"{"earliest":null,"latest":null}"#
        let written = #""constraints":{"/time":{"after":"d"}}"#
        #expect(writer.write(sut.json) == """
            {"refused":{"phase":"time","reasons":[{\(written),"id":"c",\
            "points":[{"allows":\(range),"point":{"calendar":"c"}},\
            {"allows":\(range),"point":{"calendar":"c","era":"a"}},\
            {"allows":\(range),"point":{"calendar":"c","era":"b"}}]},\
            {\(written),"id":"e","points":[{"allows":\(range),"point":{"event":"e","point":"start"}},\
            {"allows":{"earliest":{"year":3},"latest":null},"point":{"event":"e","point":"end"}},\
            {"allows":\(range),"point":{"entry":0,"event":"e","point":"end"}},\
            {"allows":\(range),"point":{"entry":1,"event":"e","point":"start"}}]},\
            {\(written),"id":"r","points":[{"allows":\(range),"point":{"recurrence":"r"}}]}]}}
            """)
    }
    
    // MARK: - Public
    // MARK: - Private
}
