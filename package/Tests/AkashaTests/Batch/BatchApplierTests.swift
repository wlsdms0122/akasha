//
//  BatchApplierTests.swift
//  AkashaTests
//

import Foundation
import SQLiteKit
import Testing
@testable import Akasha

@Suite("Batch Applier Tests")
struct BatchApplierTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let bundle: WorldBundle
    private let parser = JSONParser()
    private let empty = AcceptedBatch(rationale: "", operations: [], added: [], replaced: [], deleted: [])
    
    private let first = """
        {"rationale": "the twins", "ops": [{"op": "put", "record": {"id": "a", "type": "event", "participants": []}}, \
        {"op": "put", "record": {"id": "b", "type": "entity"}}]}
        """
    private let second = """
        {"rationale": "the funeral moves", "ops": [{"op": "put", "record": {"id": "c", "type": "entity"}}, \
        {"op": "delete", "id": "b"}, \
        {"op": "put", "record": {"id": "a", "type": "event", "participants": [{"entity": "c"}]}}]}
        """
    
    // MARK: - Initializer
    init() throws {
        folder = try TemporaryFolder()
        bundle = WorldBundle(url: folder.url.appending(path: "sollae.akasha"))
        try bundle.create()
    }
    
    // MARK: - Test
    @Test("an accepted batch is logged with its operations and the records it adds, replaces and deletes")
    func acceptsBatch() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        _ = try sut.apply(bytes(first))
        
        // When
        _ = try sut.apply(bytes(second))
        
        // Then
        let world = try bundle.read()
        guard case let .object(batch) = try parser.parse(second), case let .array(operations) = batch["ops"] else {
            Issue.record("the batch has no ops")
            return
        }
        #expect(world.log.last == LogEntry(
            batch: 2,
            rationale: "the funeral moves",
            operations: operations,
            added: ["c"],
            replaced: ["a"],
            deleted: ["b"]
        ))
    }
    
    @Test("a dry run does not wait for the write lock")
    func dryRunDoesNotWait() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        _ = try sut.apply(bytes(first))
        
        // When
        let result = try bundle.write { _ in (batch: empty, result: Result { try sut.dryRun(bytes(second)) }) }
        
        // Then
        #expect(throws: Never.self) { try result.get() }
    }
    
    @Test("an apply while another command holds the write lock refuses with locked")
    func refusesLocked() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        
        // When
        let refusal = try bundle.write { _ in
            (batch: empty, result: #expect(throws: Refusal.self) { try sut.apply(bytes(first)) })
        }
        
        // Then
        #expect(refusal == .shape(PhaseRefusal(reasons: [ShapeReason(file: "", field: nil, problem: .locked)])))
    }
    
    @Test("the shape phase lists the batch's and the validator's reasons, each where it is")
    func refusesShape() throws {
        // Given
        try Connection(path: bundle.url.appending(path: "world.db").path(percentEncoded: false)).write { database in
            try database.execute(#"INSERT INTO records VALUES ('z', '{"id": "z"}')"#)
        }
        let validator = RecordValidatorMock(shape: { copy throws(PhaseRefusal<ShapeReason>) in
            throw PhaseRefusal(reasons: [
                copy.reason(about: "a", field: "/n", problem: .missing),
                copy.reason(about: "z", field: "", problem: .form)
            ])
        })
        let sut = BatchApplier(bundle: bundle, validator: validator)
        let batch = """
            {"rationale": "", "x": 1, "ops": [{"op": "put", "record": {"id": "c", "type": "t"}}, \
            {"op": "put", "record": {"id": "a", "type": "t"}}]}
            """
        
        // When
        let refusal = #expect(throws: Refusal.self) { try sut.apply(bytes(batch)) }
        
        // Then
        #expect(refusal == .shape(PhaseRefusal(reasons: [
            ShapeReason(file: nil, field: "/x", problem: .extra),
            ShapeReason(operation: 1, id: "a", file: nil, field: "/n", problem: .missing),
            ShapeReason(id: "z", file: "records/z", field: "", problem: .form)
        ])))
        #expect(validator.phases == ["shape"])
        #expect(try bundle.read().log.isEmpty)
    }
    
    @Test("the first phase after shape that finds anything refuses, and the phases after it are not run")
    func stopsAtFirstStage() throws {
        // Given
        let reason = ReferenceReason(id: "a", field: "/at", target: "x", problem: .absent)
        let validator = RecordValidatorMock(reference: { _ throws(PhaseRefusal<ReferenceReason>) in
            throw PhaseRefusal(reasons: [reason])
        })
        let sut = BatchApplier(bundle: bundle, validator: validator)
        
        // When
        #expect(throws: Refusal.self) { try sut.apply(bytes(first)) }
        
        // Then
        #expect(validator.phases == ["shape", "reference"])
    }
    
    @Test("a checks refusal comes after every other phase and writes nothing")
    func refusesChecks() throws {
        // Given
        let reason = CheckReason(check: "travel", fields: [JSONMember(name: "entity", value: .string("b"))])
        let validator = RecordValidatorMock(check: { _ throws(PhaseRefusal<CheckReason>) in
            throw PhaseRefusal(reasons: [reason])
        })
        let sut = BatchApplier(bundle: bundle, validator: validator)
        
        // When
        #expect(throws: Refusal.self) { try sut.apply(bytes(first)) }
        
        // Then
        #expect(validator.phases == ["shape", "reference", "time", "checks"])
        #expect(try bundle.read() == World(version: .implementation, records: [], log: []))
        #expect(throws: Never.self) { try bundle.write { _ in (batch: empty, result: ()) } }
    }
    
    // MARK: - Public
    // MARK: - Private
    private func bytes(_ text: String) -> [UInt8] {
        Array(text.utf8)
    }
}
