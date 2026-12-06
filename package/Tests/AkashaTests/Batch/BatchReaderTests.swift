//
//  BatchReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Batch Reader Tests")
struct BatchReaderTests {
    // MARK: - Property
    private let sut = BatchReader()
    private let parser = JSONParser()
    
    /// Each case is a batch not of its form and the reasons it has.
    private static let faults: [(String, [ShapeReason])] = [
        ("[]", [reason(nil, "", .form)]),
        (#"{"ops": [{"op": "delete", "id": "a"}]}"#, [reason(nil, "/rationale", .missing)]),
        (#"{"rationale": 1, "ops": []}"#, [reason(nil, "/rationale", .form), reason(nil, "/ops", .form)]),
        (#"{"rationale": "", "x~/": 1}"#, [reason(nil, "/ops", .missing), reason(nil, "/x~0~1", .extra)]),
        (#"{"rationale": "", "ops": {}}"#, [reason(nil, "/ops", .form)]),
        (
            """
            {"rationale": "", "ops": [1, {"op": "move"}, {"id": "a"}, {"op": "put"}, {"op": "put", "record": []}, \
            {"op": "put", "record": {"type": "x"}}, {"op": "put", "record": {"id": 1}}, {"op": "delete"}, \
            {"op": "delete", "id": 2}, {"op": "delete", "id": "a", "why": ""}, {"op": ["put"]}]}
            """,
            [
                reason(0, "", .form),
                reason(1, "", .form),
                reason(2, "", .form),
                reason(3, "/record", .missing),
                reason(4, "/record", .form),
                reason(5, "/record/id", .missing),
                reason(6, "/record/id", .form),
                reason(7, "/id", .missing),
                reason(8, "/id", .form),
                reason(9, "/why", .extra),
                reason(10, "", .form)
            ]
        )
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a batch or an operation not of its form has a reason for each fault", arguments: faults)
    func findsFaults(text: String, expected: [ShapeReason]) throws {
        // Given
        let value = try parser.parse(text)
        var reasons: [ShapeReason] = []
        
        // When
        _ = sut.read(value, reasons: &reasons)
        
        // Then
        #expect(PhaseRefusal(reasons: reasons) == PhaseRefusal(reasons: expected))
    }
    
    @Test("an operation that can be applied is read in order with its index, even beside a fault of its form")
    func readsOperations() throws {
        // Given
        let value = try parser.parse(
            """
            {"rationale": "the twins", "ops": [{"op": "put", "record": {"id": "a", "type": "t"}, "x": 1}, \
            {"op": "move"}, {"op": "delete", "id": "b"}]}
            """
        )
        var reasons: [ShapeReason] = []
        
        // When
        let batch = sut.read(value, reasons: &reasons)
        
        // Then
        #expect(batch.rationale == "the twins")
        #expect(batch.operations.map(\.json) == [
            try parser.parse(#"{"op": "put", "record": {"id": "a", "type": "t"}}"#),
            try parser.parse(#"{"op": "delete", "id": "b"}"#)
        ])
        #expect(batch.operations.map { index(of: $0) } == [0, 2])
        let expected = [reason(0, "/x", .extra), reason(1, "", .form)]
        #expect(PhaseRefusal(reasons: reasons) == PhaseRefusal(reasons: expected))
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func reason(_ operation: Int?, _ field: String, _ problem: ShapeProblem) -> ShapeReason {
        ShapeReason(operation: operation, file: nil, field: field, problem: problem)
    }
    
    private func reason(_ operation: Int?, _ field: String, _ problem: ShapeProblem) -> ShapeReason {
        BatchReaderTests.reason(operation, field, problem)
    }
    
    private func index(of operation: Operation) -> Int {
        switch operation {
        case let .put(_, index), let .delete(_, index):
            return index
        }
    }
}
