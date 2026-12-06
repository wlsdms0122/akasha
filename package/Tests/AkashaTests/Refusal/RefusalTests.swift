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
    @Test("a shape refusal writes its phase and its reasons, every field of a reason, null where it has none")
    func writesShapeRefusal() {
        // Given
        let reasons = [
            ShapeReason(operation: 2, id: "a", file: nil, field: "/type", problem: .missing),
            ShapeReason(file: "", field: nil, problem: .locked)
        ]
        
        // When
        let sut = Refusal.shape(PhaseRefusal(reasons: reasons))
        
        // Then
        #expect(writer.write(sut.json) == """
            {"refused":{"phase":"shape","reasons":[{"field":null,"file":"","id":null,"op":null,"problem":"locked"},\
            {"field":"/type","file":null,"id":"a","op":2,"problem":"missing"}]}}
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
    
    @Test("a time refusal writes a recurrence's first point with its allowed range")
    func writesTimeRefusal() throws {
        // Given
        let date = try #require(JSONObject(members: [JSONMember(name: "year", value: JSONValue(3))]))
        let first = JSONMember(name: "/first", value: try parser.parse(#"{"after": "d"}"#))
        let constraints = try #require(JSONObject(members: [first]))
        let reasons = [
            TimeReason(
                id: "r",
                constraints: constraints,
                points: [PointRange(point: .recurrence("r"), allows: TimeRange(earliest: date, latest: nil))]
            )
        ]
        
        // When
        let sut = Refusal.time(PhaseRefusal(reasons: reasons))
        
        // Then
        #expect(writer.write(sut.json) == """
            {"refused":{"phase":"time","reasons":[{"constraints":{"/first":{"after":"d"}},"id":"r",\
            "points":[{"allows":{"earliest":{"year":3},"latest":null},"point":{"recurrence":"r"}}]}]}}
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
        let sut = Refusal.checks(PhaseRefusal(reasons: [reason]), impact: impact)
        
        // Then
        #expect(writer.write(sut.json) == """
            {"impact":{"age":[],"fluent":[],"moved":[],"open":[],"order":[],\
            "records":[{"change":"added","id":"b"},{"change":"deleted","id":"c"}],"truth":[]},\
            "refused":{"phase":"checks","reasons":[{"check":"travel","entity":"orban","route":null}]}}
            """)
    }
    
    // MARK: - Public
    // MARK: - Private
}
