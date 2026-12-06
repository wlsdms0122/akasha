//
//  BatchApplierTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Batch Applier Tests")
struct BatchApplierTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let bundle: WorldBundle
    private let parser = JSONParser()
    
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
    @Test("an accepted batch replaces the world with the copy, is logged with its changes and reports its impact")
    func acceptsBatch() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        _ = try sut.apply(bytes(first))
        
        // When
        let impact = try sut.apply(bytes(second))
        
        // Then
        let entities = EntityChange(old: try parser.parse("[]"), new: try parser.parse(#"[{"entity": "c"}]"#))
        #expect(impact == Impact(records: [
            .replaced("a", fields: [.changed("participants", entities: entities)]),
            .deleted("b"),
            .added("c")
        ]))
        let world = try bundle.read()
        #expect(world.records == [
            try record(#"{"id": "a", "type": "event", "participants": [{"entity": "c"}]}"#),
            try record(#"{"id": "c", "type": "entity"}"#)
        ])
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
    
    @Test("a dry run reports what apply would, writes nothing and does not wait for the write lock")
    func dryRunWritesNothing() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        _ = try sut.apply(bytes(first))
        let before = try bundle.read()
        let lock = try bundle.lock()
        
        // When
        let impact = try sut.dryRun(bytes(second))
        
        // Then
        try lock.release()
        #expect(try bundle.read() == before)
        let applied = try sut.apply(bytes(second))
        #expect(impact == applied)
    }
    
    @Test("a batch that is not JSON refuses at the shape phase with one reason at the whole batch")
    func refusesNotJSON() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        
        // When
        let refusal = #expect(throws: Refusal.self) { try sut.apply(bytes(#"{"rationale": "\ud800", "ops": []}"#)) }
        
        // Then
        #expect(refusal == .shape(PhaseRefusal(reasons: [ShapeReason(file: nil, field: "", problem: .form)])))
    }
    
    @Test("an apply while another command holds the write lock refuses with locked")
    func refusesLocked() throws {
        // Given
        let sut = BatchApplier(bundle: bundle, validator: RecordValidatorMock())
        let lock = try bundle.lock()
        
        // When
        let refusal = #expect(throws: Refusal.self) { try sut.apply(bytes(first)) }
        
        // Then
        try lock.release()
        #expect(refusal == .shape(PhaseRefusal(reasons: [ShapeReason(file: "", field: nil, problem: .locked)])))
    }
    
    @Test("the shape phase lists the batch's, the records' and the validator's reasons, each where its record is from")
    func refusesShape() throws {
        // Given
        try database().execute(#"INSERT INTO records VALUES ('z', '{"id": "z"}')"#)
        let validator = RecordValidatorMock(shape: { copy throws(PhaseRefusal<ShapeReason>) in
            throw PhaseRefusal(reasons: [copy.reason(about: "a", field: "/n", problem: .missing)])
        })
        let sut = BatchApplier(bundle: bundle, validator: validator)
        let batch = """
            {"rationale": "", "ops": [{"op": "put", "record": {"id": "Bad", "type": "t"}}, \
            {"op": "delete", "id": "q"}, {"op": "put", "record": {"id": "a"}}, \
            {"op": "put", "record": {"id": "a", "type": 1}}, {"op": "move"}]}
            """
        
        // When
        let refusal = #expect(throws: Refusal.self) { try sut.apply(bytes(batch)) }
        
        // Then
        #expect(refusal == .shape(PhaseRefusal(reasons: [
            ShapeReason(operation: 0, id: "Bad", file: nil, field: "/id", problem: .form),
            ShapeReason(operation: 1, id: "q", file: nil, field: "/id", problem: .absent),
            ShapeReason(operation: 3, id: "a", file: nil, field: "", problem: .form),
            ShapeReason(operation: 3, id: "a", file: nil, field: "/n", problem: .missing),
            ShapeReason(operation: 4, file: nil, field: "", problem: .form),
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
        let refusal = #expect(throws: Refusal.self) { try sut.apply(bytes(first)) }
        
        // Then
        #expect(refusal == .reference(PhaseRefusal(reasons: [reason])))
        #expect(validator.phases == ["shape", "reference"])
        #expect(try bundle.read().records.isEmpty)
    }
    
    @Test("a checks refusal reports the impact the batch would have had and writes nothing")
    func refusesChecksWithImpact() throws {
        // Given
        let reason = CheckReason(check: "travel", fields: [JSONMember(name: "entity", value: .string("b"))])
        let validator = RecordValidatorMock(check: { _ throws(PhaseRefusal<CheckReason>) in
            throw PhaseRefusal(reasons: [reason])
        })
        let sut = BatchApplier(bundle: bundle, validator: validator)
        
        // When
        let refusal = #expect(throws: Refusal.self) { try sut.apply(bytes(first)) }
        
        // Then
        let impact = Impact(records: [.added("a"), .added("b")])
        #expect(refusal == .checks(PhaseRefusal(reasons: [reason]), impact: impact))
        #expect(validator.phases == ["shape", "reference", "time", "checks"])
        #expect(try bundle.read() == World(version: .implementation, records: [], log: []))
        let next = try bundle.lock()
        try next.release()
    }
    
    @Test("a batch whose stays lie too near for the route between them is refused at the checks phase")
    func refusesTravel() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "inn", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "route", "id": "rt", "a": "inn", "b": "keep", "travel": {"day": 3}}"#,
            TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", "participants": [{"entity": "mara"}]"#),
            TimeFixture.event("ev_b", #"\#(TimeFixture.day(2)), "place": "keep", "participants": [{"entity": "mara"}]"#)
        ]
        let operations = records.map { #"{"op": "put", "record": \#($0)}"# }.joined(separator: ", ")
        let sut = BatchApplier(bundle: bundle, validator: CanonValidator())
        
        // When
        let refusal = #expect(throws: Refusal.self) {
            try sut.apply(bytes(#"{"rationale": "the ride", "ops": [\#(operations)]}"#))
        }
        
        // Then
        let gap = try parser.parse(#"{"value": 48, "strict": true}"#)
        let reason = CheckReason(check: "travel", fields: [
            JSONMember(name: "entity", value: .string("mara")),
            JSONMember(name: "stays", value: .array([.string("ev_a"), .string("ev_b")])),
            JSONMember(name: "gap", value: gap),
            JSONMember(name: "needed", value: JSONValue(72)),
            JSONMember(name: "route", value: .string("rt"))
        ])
        let first = try parser.parse(#"""
            {"earliest": {"year": 1, "month": 1, "day": 1, "hour": 0},
             "latest": {"year": 1, "month": 1, "day": 1, "hour": 23}}
            """#)
        let second = try parser.parse(#"""
            {"earliest": {"year": 1, "month": 1, "day": 2, "hour": 0},
             "latest": {"year": 1, "month": 1, "day": 2, "hour": 23}}
            """#)
        let ages = try parser.parse(#"{"least": 0, "most": null}"#)
        let way = try parser.parse(#"""
            {"kind": "route", "entity": "mara", "places": ["inn", "keep"],
             "trips": [{"stays": ["ev_a", "ev_b"], "gap": {"value": 48, "strict": true}}], "known": 72}
            """#)
        let impact = Impact(
            records: [.added("cal"), .added("ev_a", range: first), .added("ev_b", range: second)]
                + ["inn", "keep", "mara", "rt"].map { .added($0) },
            order: [OrderChange(first: "ev_a", second: "ev_b", old: nil, new: .before)],
            age: ["ev_a", "ev_b"].map { event in
                AgeChange(event: event, entity: "mara", stage: nil, old: .null, new: ages, branch: nil)
            },
            open: [OpenChange(question: way, change: "opened", branch: nil)]
        )
        #expect(refusal == .checks(PhaseRefusal(reasons: [reason]), impact: impact))
        #expect(try bundle.read().records.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func bytes(_ text: String) -> [UInt8] {
        Array(text.utf8)
    }
    
    private func record(_ text: String) throws -> Record {
        guard case let .object(object) = try parser.parse(text) else { throw JSONParseError.syntax(offset: 0) }
        
        return try #require(Record(object))
    }
    
    private func database() throws -> Database {
        try Database(path: bundle.url.appending(path: "world.db").path(percentEncoded: false), creating: false)
    }
}
