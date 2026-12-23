//
//  ImpactReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Impact Reader Tests")
struct ImpactReaderTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    private let parser = JSONParser()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("where the world before does not pass the phases, the impact is its records alone")
    func readsRecordsAlone() throws {
        // Given
        let after = [TimeFixture.calendar, TimeFixture.event("ev_a", TimeFixture.day(1))]
        let sut = ImpactReader(before: { nil }, after: try history(after), puts: ["ev_a"])
        
        // When
        let impact = sut.impact(of: try changes([TimeFixture.calendar], after))
        
        // Then
        #expect(writer.write(impact.json) == (try expected(#"""
            {"records": [{"id": "ev_a", "change": "added",
                          "range": {"earliest": {"year": 1, "month": 1, "day": 1, "hour": 0},
                                    "latest": {"year": 1, "month": 1, "day": 1, "hour": 23}}}],
             "moved": [], "order": [], "age": [], "fluent": [], "truth": [], "open": []}
            """#)))
    }
    
    @Test("where a world's history is not found, every entry is read, as each reads that")
    func readsEveryRecordWhereUnfound() throws {
        // Given
        let talk = TimeFixture.event(
            "ev_talk",
            #"""
            \#(TimeFixture.day(1)), "participants": [{"entity": "ana"}],
            "effects": [{"kind": "says", "entity": "ana", "that": {"text": "the well is poisoned"}}]
            """#
        )
        let before = [TimeFixture.calendar, #"{"type": "entity", "id": "ana", "kind": "person"}"#, talk]
        let after = before + [
            #"{"type": "entity", "id": "bo", "kind": "person"}"#,
            TimeFixture.statement(
                "st_calm",
                #"""
                {"not": {"fluent": {"kind": "attribute", "entity": "bo", "key": "mood", "value": "calm"},
                 "at": [{"at": {"month": 2}}, {"part": "night"}]}}
                """#
            )
        ]
        let puts: Set<String> = ["bo", "st_calm"]
        let limits = ResourceLimits([.periodWindows: 1])
        let old = try history(before)
        let sut = ImpactReader(
            before: { old },
            after: try ResourceLimits.$current.withValue(limits) { try history(after) },
            puts: puts
        )
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(limits.reached == [.periodWindows])
        #expect(writer.write(impact.json).contains(#"{"claim":"ev_talk/0","new":"undecided","old":"open"}"#))
    }
    
    @Test("records replaced in fields Akasha computes nothing from reach nothing, and the world before is not read")
    func readsRecordsAloneWhereFieldsAreUnread() throws {
        // Given
        let fields = #"\#(TimeFixture.day(1)), "participants": [{"entity": "ana"}]"#
        let before = [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "ana", "kind": "person", "name": "Ana"}"#,
            #"{"type": "event", "id": "ev_a", "summary": "Ana comes", \#(fields)}"#
        ]
        let after = [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "ana", "kind": "person", "name": "Anna", "aliases": ["Annie"]}"#,
            #"{"type": "event", "id": "ev_a", "summary": "Anna comes home", \#(fields)}"#
        ]
        var reads = 0
        let old = try history(before)
        let sut = ImpactReader(
            before: {
                reads += 1
                return old
            },
            after: try history(after),
            puts: ["ana", "ev_a"]
        )
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(reads == 0)
        #expect(writer.write(impact.json) == (try expected(#"""
            {"records": [{"id": "ana", "change": "replaced",
                          "fields": [{"field": "/aliases", "change": "added"},
                                     {"field": "/name", "change": "changed"}]},
                         {"id": "ev_a", "change": "replaced", "fields": [{"field": "/summary", "change": "changed"}]}],
             "moved": [], "order": [], "age": [], "fluent": [], "truth": [], "open": []}
            """#)))
    }
    
    @Test("a record replaced in a field Akasha reads has the world before read")
    func readsWorldBeforeWhereFieldIsRead() throws {
        // Given
        let before = [TimeFixture.calendar, TimeFixture.event("ev_a", TimeFixture.day(1))]
        let after = [TimeFixture.calendar, TimeFixture.event("ev_a", TimeFixture.day(2))]
        var reads = 0
        let old = try history(before)
        let sut = ImpactReader(
            before: {
                reads += 1
                return old
            },
            after: try history(after),
            puts: ["ev_a"]
        )
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(reads == 1)
        #expect(impact.moved.map(\.id) == ["ev_a"])
    }
    
    // MARK: - Public
    // MARK: - Private
    private func history(_ texts: [String]) throws -> WorldHistory {
        try CanonValidator().time(try fixture.canon(texts))
    }
    
    /// The records part of the batch that makes `after` of `before`.
    private func changes(_ before: [String], _ after: [String]) throws -> [RecordChange] {
        let old = try before.map { try record($0) }
        let new = try after.map { try record($0) }
        var copy = WorldCopy(records: old)
        for (index, record) in new.enumerated() {
            copy.put(record, at: index)
        }
        for record in old where !new.contains(where: { $0.id == record.id }) {
            _ = copy.delete(record.id)
        }
        
        return copy.changes
    }
    
    private func record(_ text: String) throws -> Record {
        guard let record = Record(try fixture.object(text)) else { throw JSONParseError.syntax(offset: 0) }
        
        return record
    }
    
    private func expected(_ text: String) throws -> String {
        writer.write(try parser.parse(Array(text.utf8)))
    }
}
