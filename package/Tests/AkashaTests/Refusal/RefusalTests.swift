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
    @Test("a shape refusal writes its stage and its reasons, every field of a reason, null where it has none")
    func writesShapeRefusal() {
        // Given
        let reasons = [
            ShapeReason(operation: 2, id: "a", file: nil, field: "/type", problem: .missing),
            ShapeReason(file: "", field: nil, problem: .locked)
        ]
        
        // When
        let sut = Refusal.shape(StageRefusal(reasons: reasons))
        
        // Then
        #expect(writer.write(sut.json) == """
            {"refused":{"reasons":[{"field":null,"file":"","id":null,"op":null,"problem":"locked"},\
            {"field":"/type","file":null,"id":"a","op":2,"problem":"missing"}],"stage":"shape"}}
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
        let sut = Refusal.reference(StageRefusal(reasons: reasons))
        
        // Then
        #expect(writer.write(sut.json) == """
            {"refused":{"reasons":[{"field":"/at","id":"a","problem":"absent","target":"z"},\
            {"field":"/participants/0/entity","id":"a","problem":"mismatch","target":"y"},\
            {"field":"/at","id":"b","problem":"absent","target":"x"}],"stage":"reference"}}
            """)
    }
    
    @Test("a time refusal writes what each record says and its points in order, with the ranges allowed them")
    func writesTimeRefusal() throws {
        // Given
        let date = try #require(JSONObject(members: [JSONMember(name: "year", value: JSONValue(3))]))
        let unbounded = TimeRange(earliest: nil, latest: nil)
        let time = JSONMember(name: "/time", value: try parser.parse(#"{"after": "d"}"#))
        let says = try #require(JSONObject(members: [time]))
        let reasons = [
            TimeReason(
                id: "e",
                says: says,
                points: [
                    PointRange(point: .entry("e", index: 1, .start), allows: unbounded),
                    PointRange(point: .event("e", .end), allows: TimeRange(earliest: date, latest: nil)),
                    PointRange(point: .entry("e", index: 0, .end), allows: unbounded),
                    PointRange(point: .event("e", .start), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "c",
                says: says,
                points: [
                    PointRange(point: .calendar("c", era: "b"), allows: unbounded),
                    PointRange(point: .calendar("c", era: nil), allows: unbounded),
                    PointRange(point: .calendar("c", era: "a"), allows: unbounded)
                ]
            ),
            TimeReason(id: "r", says: says, points: [PointRange(point: .recurrence("r"), allows: unbounded)])
        ]
        
        // When
        let sut = Refusal.time(StageRefusal(reasons: reasons))
        
        // Then
        let range = #"{"earliest":null,"latest":null}"#
        let written = #""says":{"/time":{"after":"d"}}"#
        #expect(writer.write(sut.json) == """
            {"refused":{"reasons":[{"id":"c","points":[{"allows":\(range),"point":{"calendar":"c"}},\
            {"allows":\(range),"point":{"calendar":"c","era":"a"}},\
            {"allows":\(range),"point":{"calendar":"c","era":"b"}}],\(written)},\
            {"id":"e","points":[{"allows":\(range),"point":{"event":"e","point":"start"}},\
            {"allows":{"earliest":{"year":3},"latest":null},"point":{"event":"e","point":"end"}},\
            {"allows":\(range),"point":{"entry":0,"event":"e","point":"end"}},\
            {"allows":\(range),"point":{"entry":1,"event":"e","point":"start"}}],\(written)},\
            {"id":"r","points":[{"allows":\(range),"point":{"recurrence":"r"}}],\(written)}],"stage":"time"}}
            """)
    }
    
    @Test("a checks refusal writes the check, its fields and the impact the batch would have had")
    func writesCheckRefusal() {
        // Given
        let reason = CheckReason(
            check: "travel",
            fields: [
                JSONMember(name: "entity", value: .string("orban")),
                JSONMember(name: "route", value: .null)
            ]
        )
        let impact = Impact(records: [.added("b"), .deleted("c")])
        
        // When
        let sut = Refusal.checks(StageRefusal(reasons: [reason]), impact: impact)
        
        // Then
        #expect(writer.write(sut.json) == """
            {"impact":{"age":[],"fluent":[],"moved":[],"open":[],"order":[],\
            "records":[{"change":"added","id":"b"},{"change":"deleted","id":"c"}],"truth":[]},\
            "refused":{"reasons":[{"check":"travel","entity":"orban","route":null}],"stage":"checks"}}
            """)
    }
    
    // MARK: - Public
    // MARK: - Private
}
