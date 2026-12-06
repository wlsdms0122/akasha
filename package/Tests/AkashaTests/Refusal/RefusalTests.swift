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
    
    // MARK: - Public
    // MARK: - Private
}
