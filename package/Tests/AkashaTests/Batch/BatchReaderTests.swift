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
    
    // MARK: - Initializer
    // MARK: - Test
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
    }
    
    // MARK: - Public
    // MARK: - Private
    private func index(of operation: Operation) -> Int {
        switch operation {
        case let .put(_, index), let .delete(_, index):
            return index
        }
    }
}
