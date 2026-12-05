//
//  ImpactReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Impact Reader Tests")
struct ImpactReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let orin = #"{"type": "entity", "id": "orin", "kind": "person"}"#
    private static let born = #""effects": [{"kind": "exists", "entity": "mara"}]"#
    /// Mara says, at day 10, that `ev_b` ends before `ev_a` starts.
    private static let saying = TimeFixture.event("ev_q", #"""
        \#(TimeFixture.day(10)), "effects": [{"kind": "says", "entity": "mara",
        "claim": {"precedes": {"a": "ev_b", "b": "ev_a"}}}]
        """#)
    
    private let fixture = TimeFixture()
    private let parser = JSONParser()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an added event's entry in records holds its range")
    func writesAddedRange() throws {
        // Given
        let before = [TimeFixture.calendar]
        let after = before + [TimeFixture.event("ev_a", TimeFixture.day(1))]
        let sut = try reader(before, after, puts: ["ev_a"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(try part("records", of: impact) == expected(#"""
            [{"id": "ev_a", "change": "added",
              "range": {"earliest": {"year": 1, "month": 1, "day": 1, "hour": 0},
                        "latest": {"year": 1, "month": 1, "day": 1, "hour": 23}}}]
            """#))
    }
    
    @Test("an event the batch puts or moves through what it puts is moved, narrowed, widened or shifted")
    func readsMoved() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_c", #""time": [{"after": "ev_a"}, {"at": {"year": 1, "month": 1}}]"#),
            TimeFixture.event("ev_d", TimeFixture.day(5))
        ]
        let after = [
            TimeFixture.calendar,
            TimeFixture.event("ev_a", TimeFixture.day(3)),
            before[2],
            TimeFixture.event("ev_d", #""time": {"at": {"year": 1, "month": 1}}"#)
        ]
        let sut = try reader(before, after, puts: ["ev_a", "ev_d"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        let day1 = days(1, 1)
        let day3 = days(3, 3)
        let day5 = days(5, 5)
        let fromDay1 = days(1, 31)
        let fromDay3 = days(3, 31)
        let shifted = #"{"old": \#(day1), "new": \#(day3), "change": "shifted"}"#
        let narrowed = #"{"old": \#(fromDay1), "new": \#(fromDay3), "change": "narrowed"}"#
        let widened = #"{"old": \#(day5), "new": \#(fromDay1), "change": "widened"}"#
        let moved = try part("moved", of: impact)
        #expect(moved == (try expected(#"""
            [{"id": "ev_a", "put": true, "start": \#(shifted), "end": \#(shifted)},
             {"id": "ev_c", "put": false, "start": \#(narrowed), "end": \#(narrowed)},
             {"id": "ev_d", "put": true, "start": \#(widened), "end": \#(widened)}]
            """#)))
    }
    
    @Test("a world without a reference calendar is compared as if on the calendar of the other")
    func readsMovedWithoutCalendar() throws {
        // Given
        let before = [TimeFixture.calendar, TimeFixture.event("ev_a", TimeFixture.day(1))]
        let after = [TimeFixture.event("ev_a", "")]
        let sut = try reader(before, after, puts: ["ev_a"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        let widened = #"{"old": \#(days(1, 1)), "new": {"earliest": null, "latest": null}, "change": "widened"}"#
        #expect(try part("moved", of: impact) == expected(#"""
            [{"id": "ev_a", "put": true, "start": \#(widened), "end": \#(widened)}]
            """#))
    }
    
    @Test("order lists a moved pair whose order differs and an added event's pairs whose order is not open")
    func readsOrder() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_b", TimeFixture.day(5))
        ]
        let after = [
            TimeFixture.calendar,
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_b", TimeFixture.day(1)),
            TimeFixture.event("ev_c", TimeFixture.day(3))
        ]
        let sut = try reader(before, after, puts: ["ev_b", "ev_c"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(try part("order", of: impact) == expected(#"""
            [{"a": "ev_a", "b": "ev_b", "old": "before", "new": "open"},
             {"a": "ev_a", "b": "ev_c", "old": null, "new": "before"},
             {"a": "ev_b", "b": "ev_c", "old": null, "new": "before"}]
            """#))
    }
    
    @Test("age lists an entry whose ages differ and an added event's entries, but not equal ages")
    func readsAge() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            ImpactReaderTests.mara,
            ImpactReaderTests.orin,
            TimeFixture.event("ev_birth", "\(TimeFixture.year(1)), \(ImpactReaderTests.born)"),
            TimeFixture.event("ev_x", #"""
                "time": {"at": {"year": 5, "month": 2}}, "participants": [{"entity": "mara"}, {"entity": "orin"}]
                """#)
        ]
        let after = Array(before.prefix(4)) + [
            TimeFixture.event("ev_x", #"""
                "time": {"at": {"year": 7, "month": 2}}, "participants": [{"entity": "mara"}, {"entity": "orin"}]
                """#),
            TimeFixture.event("ev_y", #"\#(TimeFixture.year(3)), "participants": [{"entity": "mara"}]"#)
        ]
        let sut = try reader(before, after, puts: ["ev_x", "ev_y"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(try part("age", of: impact) == expected(#"""
            [{"event": "ev_x", "entity": "mara", "stage": null,
              "old": {"least": 4, "most": 4}, "new": {"least": 6, "most": 6}},
             {"event": "ev_y", "entity": "mara", "stage": null, "old": null, "new": {"least": 1, "most": 2}}]
            """#))
    }
    
    @Test("truth lists a new statement, a gone one and a claim whose truth differs")
    func readsTruth() throws {
        // Given
        let before = [
            TimeFixture.calendar,
            ImpactReaderTests.mara,
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_b", ""),
            ImpactReaderTests.saying,
            TimeFixture.statement("st_old", #"{"precedes": {"a": "ev_a", "b": "ev_q"}}"#)
        ]
        let after = Array(before.prefix(2)) + [
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_b", TimeFixture.day(5)),
            ImpactReaderTests.saying,
            TimeFixture.statement("st_new", #"{"precedes": {"a": "ev_a", "b": "ev_b"}}"#)
        ]
        let sut = try reader(before, after, puts: ["ev_b", "st_new"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(try part("truth", of: impact) == expected(#"""
            [{"claim": "ev_q/0", "old": "open", "new": "false"},
             {"statement": "st_new", "old": null, "new": "true"},
             {"statement": "st_old", "old": "true", "new": null}]
            """#))
    }
    
    @Test("in a world with branches, age and truth are read in each branch and ordered by it last")
    func readsBranches() throws {
        // Given
        let shared = [
            TimeFixture.calendar,
            ImpactReaderTests.mara,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            TimeFixture.event("ev_a", TimeFixture.day(1)),
            TimeFixture.event("ev_birth", "\(TimeFixture.year(1)), \(ImpactReaderTests.born)"),
            ImpactReaderTests.saying
        ]
        let before = shared + [
            TimeFixture.event("ev_b", ""),
            TimeFixture.event("ev_x", #""time": {"at": {"year": 5, "month": 2}}, "participants": [{"entity": "mara"}]"#)
        ]
        let after = shared + [
            TimeFixture.event("ev_b", TimeFixture.day(5)),
            TimeFixture.event("ev_x", #"""
                "time": {"at": {"year": 7, "month": 2}}, "participants": [{"entity": "mara"}]
                """#),
            TimeFixture.event("ev_y", #"""
                "time": {"at": {"year": 3, "month": 2}}, "branches": ["br_b"], "participants": [{"entity": "mara"}]
                """#)
        ]
        let sut = try reader(before, after, puts: ["ev_b", "ev_x", "ev_y"])
        
        // When
        let impact = sut.impact(of: try changes(before, after))
        
        // Then
        #expect(try part("age", of: impact) == expected(#"""
            [{"event": "ev_x", "entity": "mara", "stage": null,
              "old": {"least": 4, "most": 4}, "new": {"least": 6, "most": 6}, "branch": "br_a"},
             {"event": "ev_x", "entity": "mara", "stage": null,
              "old": {"least": 4, "most": 4}, "new": {"least": 6, "most": 6}, "branch": "br_b"},
             {"event": "ev_y", "entity": "mara", "stage": null, "old": null, "new": {"least": 2, "most": 2},
              "branch": "br_b"}]
            """#))
        #expect(try part("truth", of: impact) == expected(#"""
            [{"claim": "ev_q/0", "old": "open", "new": "false", "branch": "br_a"},
             {"claim": "ev_q/0", "old": "open", "new": "false", "branch": "br_b"}]
            """#))
    }
    
    @Test("where the world before does not pass the stages, the impact is its records alone")
    func readsRecordsAlone() throws {
        // Given
        let after = [TimeFixture.calendar, TimeFixture.event("ev_a", TimeFixture.day(1))]
        let sut = ImpactReader(before: nil, after: try history(after), puts: ["ev_a"])
        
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
    
    // MARK: - Public
    // MARK: - Private
    private func reader(_ before: [String], _ after: [String], puts: Set<String>) throws -> ImpactReader {
        ImpactReader(before: try history(before), after: try history(after), puts: puts)
    }
    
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
    
    private func part(_ name: String, of impact: Impact) throws -> String {
        guard case let .object(object) = impact.json, let part = object[name] else {
            throw JSONParseError.syntax(offset: 0)
        }
        
        return writer.write(part)
    }
    
    /// The range from the first hour of day `first` to the last hour of day `last` of month 1 of year 1.
    private func days(_ first: Int, _ last: Int) -> String {
        #"""
        {"earliest": {"year": 1, "month": 1, "day": \#(first), "hour": 0},
         "latest": {"year": 1, "month": 1, "day": \#(last), "hour": 23}}
        """#
    }
    
    private func expected(_ text: String) throws -> String {
        writer.write(try parser.parse(Array(text.utf8)))
    }
}
