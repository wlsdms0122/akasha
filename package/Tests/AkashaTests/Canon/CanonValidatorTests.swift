//
//  CanonValidatorTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Canon Validator Tests")
struct CanonValidatorTests {
    // MARK: - Property
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world holding every record type, effect, proposition and time form passes the shape and reference stages")
    func acceptsEveryForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"{"type": "calendar", "id": "cal", "units": "read in a later unit"}"#,
            #"{"type": "recurrence", "id": "rec"}"#,
            #"{"type": "branch", "id": "br_a", "summary": "the course"}"#,
            #"{"type": "entity", "id": "city", "kind": "place"}"#,
            #"{"type": "entity", "id": "inn", "kind": "place", "within": "city"}"#,
            #"{"type": "entity", "id": "guild", "kind": "group"}"#,
            #"""
            {"type": "entity", "id": "mara", "kind": "person", "name": "Mara", "aliases": ["M"],
             "attributes": {"eyes": "grey"}, "relations": [{"relation": "member", "b": "guild"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_birth", "summary": "born", "time": {"at": {"year": 1, "month": 2}},
             "effects": [{"kind": "exists", "entity": "mara"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_meeting", "summary": "meeting", "place": "inn", "public": true,
             "time": [{"after": "ev_birth", "offset": {"year": 20}, "ordinal": true, "part": "night"},
                      {"before": {"event": "ev_birth", "point": "end"}, "within": {"day": 3}}],
             "duration": {"hour": 2},
             "participants": [
               {"entity": "mara", "stage": "ev_birth", "role": "host", "place": "city", "from": {"after": "ev_birth"},
                "to": "ev_birth", "lived": {"hour": 1}, "knows": false},
               {"entity": "mara", "from": {"part": {"calendar": "cal", "part": ["dawn"]}}}],
             "involves": [{"entity": "guild"}],
             "uses": [{"entity": "mara", "of": "ev_birth"}, {"entity": "mara", "that": {"text": "x"}}],
             "occurrence_of": "rec", "branches": ["br_a"],
             "effects": [
               {"kind": "attribute", "entity": "mara", "stage": "ev_birth", "key": "eyes", "value": null},
               {"kind": "relation", "a": "mara", "relation": "member", "b": "guild", "ends": true},
               {"kind": "location", "entity": "mara", "place": "inn", "way": "walked"},
               {"kind": "learns", "entity": "mara", "of": {"involves": "guild"},
                "from": {"entity": "mara", "stage": "ev_birth"}},
               {"kind": "learns", "entity": "mara", "that": {"did": {"event": "ev_birth"}}, "ends": true},
               {"kind": "says", "entity": "mara", "to": ["guild"],
                "claim": {"not": {"located": {"entity": "mara", "place": "city", "at": "ev_birth"}}}},
               {"kind": "believes", "entity": "mara",
                "claim": {"exists": {"entity": "guild", "at": {"part": "night"}}}},
               {"kind": "exists", "entity": "mara", "ends": true, "stage": "ev_birth"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_return", "summary": "return", "end": {"at": {"year": 30}},
             "effects": [{"kind": "exists", "entity": "mara", "from": "ev_meeting", "lived": {"year": 1}}]}
            """#,
            #"""
            {"type": "statement", "id": "st_a", "branches": ["br_a"],
             "holds": {"knows": {"that": {"says": {"entity": "mara", "that": {"text": "x", "truth": true},
                                                   "event": "ev_meeting"}},
                                 "at": [{"after": "ev_birth"}], "except": ["guild"]}}}
            """#,
            #"""
            {"type": "statement", "id": "st_b", "holds": {"in": "br_a", "holds": {
              "fluent": {"relation": {"a": "mara", "relation": "member", "b": "guild"}}, "stage": "ev_birth",
              "at": "ev_meeting"}}}
            """#,
            #"""
            {"type": "statement", "id": "st_c", "holds": {"age": {"entity": "mara", "value": 20, "at": "ev_meeting",
             "calendar": "cal"}}}
            """#,
            #"""
            {"type": "statement", "id": "st_d", "holds": {"lived": {"entity": "mara", "from": "ev_birth",
              "to": {"event": "ev_meeting", "point": "end"}, "value": {"year": 20}}}}
            """#,
            #"""
            {"type": "statement", "id": "st_e", "holds": {"elapsed": {"from": "ev_birth", "to": "ev_meeting",
             "value": {"calendar": "cal", "year": 20}}}}
            """#,
            #"{"type": "statement", "id": "st_f", "holds": {"precedes": {"a": "ev_birth", "b": "ev_meeting"}}}"#,
            #"""
            {"type": "statement", "id": "st_g", "holds": {"when": {"point": "ev_birth", "time": {"at": {"era": "new",
             "year": 1}}}}}
            """#,
            #"""
            {"type": "statement", "id": "st_h", "holds": {"believes": {"at": "ev_birth",
              "that": {"knows": {"entity": "mara", "stage": "ev_birth", "event": "ev_meeting", "at": "ev_birth"}}}}}
            """#,
            #"""
            {"type": "route", "id": "rt", "a": "inn", "b": "city", "travel": {"hour": 1}, "means": "cart",
             "period": [{"part": "day"}]}
            """#,
            #"{"type": "rule", "id": "rl", "text": "magic is rare"}"#,
            #"{"type": "open", "id": "op", "question": "who?", "about": ["mara", "ev_birth"]}"#
        )
        
        // When
        let canon = try sut.shape(copy)
        try sut.reference(canon)
        
        // Then
        #expect(canon.records.count == 21)
        #expect(canon.branches == ["br_a"])
        #expect(canon.record("ev_meeting")?.event?.participants?.map(\.entity) == ["mara", "mara"])
        #expect(canon.record("ev_return")?.event?.effects == [
            .exists(entity: "mara", change: .laterStart(from: "ev_meeting", lived: try span(#"{"year": 1}"#)))
        ])
        #expect(canon.record("cal")?.form == .calendar)
    }
    
    @Test("every value not of its form has its own reason, and a type that names no form has one at the record")
    func refusesValuesNotOfTheirForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"{"type": "dragon", "id": "smaug"}"#,
            #"{"type": "entity", "id": "lone"}"#,
            #"{"type": "entity", "id": "pat", "kind": "person", "within": "lone"}"#,
            #"""
            {"type": "event", "id": "bad", "summary": 3, "extra": 1, "duration": {"day": 1.5}, "end": "ev",
             "time": [],
             "effects": [
               {"entity": "x"},
               {"kind": "exists", "entity": "x", "ends": true, "from": "ev"},
               {"kind": "says", "entity": "x", "claim": {"did": {"event": "ev", "role": "r"}}},
               {"kind": "believes", "entity": "x", "claim": {"not": {"text": "a"}, "text": "b"}}],
             "branches": ["br", "br"]}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("smaug", "", .form),
            reason("lone", "/kind", .missing),
            reason("pat", "/within", .extra),
            reason("bad", "", .form),
            reason("bad", "/summary", .form),
            reason("bad", "/extra", .extra),
            reason("bad", "/duration/day", .form),
            reason("bad", "/end", .form),
            reason("bad", "/time", .form),
            reason("bad", "/effects/0", .form),
            reason("bad", "/effects/1", .form),
            reason("bad", "/effects/2/claim/did", .form),
            reason("bad", "/effects/3/claim", .form),
            reason("bad", "/branches/1", .form)
        ]))
    }
    
    @Test("a time form is named by the first of at, after and before it holds, and an anchor object by event alone")
    func discriminatesTimeForms() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"""
            {"type": "statement", "id": "st_a", "holds": {"when": {"point": "ev", "time": {"at": {"year": 1},
             "after": "ev"}}}}
            """#,
            #"""
            {"type": "statement", "id": "st_b", "holds": {"when": {"point": {"event": "ev", "mark": "m"},
             "time": {"part": "night"}}}}
            """#,
            #"""
            {"type": "statement", "id": "st_c", "holds": {"when": {"point": "ev", "time": {"before": "ev",
             "offset": {"day": 1}, "within": {"day": 2}}}}}
            """#,
            #"{"type": "statement", "id": "st_d", "holds": {"when": {"point": "ev", "time": {"ordinal": true}}}}"#,
            #"""
            {"type": "statement", "id": "st_e", "holds": {"age": {"entity": "x", "value": 1.5,
             "at": {"at": {"era": 1}}}}}
            """#,
            #"""
            {"type": "statement", "id": "st_f", "holds": {"elapsed": {"from": "ev", "to": "ev",
             "value": {"year": 1, "era": "new"}}}}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("st_a", "/holds/when/time/after", .extra),
            reason("st_b", "/holds/when/point", .form),
            reason("st_c", "/holds/when/time/within", .extra),
            reason("st_d", "/holds/when/time", .form),
            reason("st_e", "/holds/age/value", .form),
            reason("st_e", "/holds/age/at/at/era", .form),
            reason("st_f", "/holds/elapsed/value/era", .form)
        ]))
    }
    
    @Test("knows and believes take except without entity and stage with it, and knows holds one of event and that")
    func refusesKnowingCombinations() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"""
            {"type": "statement", "id": "st_a", "holds": {"knows": {"entity": "x", "event": "ev",
             "that": {"text": "t"}, "at": "ev"}}}
            """#,
            #"{"type": "statement", "id": "st_b", "holds": {"knows": {"stage": "ev", "event": "ev", "at": "ev"}}}"#,
            #"""
            {"type": "statement", "id": "st_c", "holds": {"believes": {"entity": "x", "that": {"text": "t"},
             "at": "ev", "except": []}}}
            """#,
            #"{"type": "statement", "id": "st_d", "holds": {"knows": {"event": "ev", "at": "ev", "except": ["x"]}}}"#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("st_a", "/holds/knows", .form),
            reason("st_b", "/holds/knows", .form),
            reason("st_c", "/holds/believes", .form)
        ]))
    }
    
    @Test("an entity has one start of a first stage, counted in each branch over the events that hold there")
    func countsFirstStartsInEachBranch() throws {
        // Given
        let sut = CanonValidator()
        let start = #"[{"kind": "exists", "entity": "mara"}]"#
        let copy = try world(
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "event", "id": "ev_a", "summary": "a", "branches": ["br_a"], "effects": \#(start)}"#,
            #"{"type": "event", "id": "ev_b", "summary": "b", "branches": ["br_b"], "effects": \#(start)}"#,
            #"{"type": "event", "id": "ev_c", "summary": "c", "effects": \#(start)}"#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_a", "/effects/0", .count, branch: .named("br_a")),
            reason("ev_c", "/effects/0", .count, branch: .named("br_a")),
            reason("ev_b", "/effects/0", .count, branch: .named("br_b")),
            reason("ev_c", "/effects/0", .count, branch: .named("br_b"))
        ]))
    }
    
    @Test("a stop is continued by one from of its entity, and places within each other form a cycle")
    func countsFromsAndFindsCycles() throws {
        // Given
        let sut = CanonValidator()
        let continuation = #"[{"kind": "exists", "entity": "mara", "from": "ev_stop"}]"#
        let copy = try world(
            #"{"type": "entity", "id": "here", "kind": "place", "within": "there"}"#,
            #"{"type": "entity", "id": "there", "kind": "place", "within": "here"}"#,
            #"{"type": "entity", "id": "room", "kind": "place", "within": "here"}"#,
            #"{"type": "event", "id": "ev_a", "summary": "a", "effects": \#(continuation)}"#,
            #"{"type": "event", "id": "ev_b", "summary": "b", "effects": \#(continuation)}"#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_a", "/effects/0", .count),
            reason("ev_b", "/effects/0", .count),
            reason("here", "/within", .cycle),
            reason("there", "/within", .cycle)
        ]))
    }
    
    @Test("an id names no record, or one not of the type, kind, start or stop its field requires")
    func refusesReferences() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            #"{"type": "branch", "id": "br_c"}"#,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"""
            {"type": "event", "id": "ev_stop", "summary": "stop", "branches": ["br_a", "br_b"],
             "effects": [{"kind": "exists", "entity": "mara", "ends": true}]}
            """#,
            #"""
            {"type": "event", "id": "ev_bad", "summary": "bad", "place": "mara", "branches": ["br_c"],
             "participants": [{"entity": "ev_stop"}, {"entity": "mara", "stage": "ev_stop"}],
             "involves": [{"entity": "nobody"}],
             "effects": [{"kind": "exists", "entity": "mara", "from": "ev_stop"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_none", "summary": "none",
             "effects": [{"kind": "exists", "entity": "mara", "from": "ev_bad"}]}
            """#
        )
        let canon = try sut.shape(copy)
        
        // When
        let refusal = #expect(throws: StageRefusal<ReferenceReason>.self) { try sut.reference(canon) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            ReferenceReason(id: "ev_bad", field: "/place", target: "mara", problem: .mismatch),
            ReferenceReason(id: "ev_bad", field: "/participants/0/entity", target: "ev_stop", problem: .mismatch),
            ReferenceReason(id: "ev_bad", field: "/participants/1/stage", target: "ev_stop", problem: .mismatch),
            ReferenceReason(id: "ev_bad", field: "/involves/0/entity", target: "nobody", problem: .absent),
            ReferenceReason(id: "ev_bad", field: "/effects/0/from", target: "ev_stop", problem: .mismatch),
            ReferenceReason(id: "ev_none", field: "/effects/0/from", target: "ev_bad", problem: .mismatch)
        ]))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func world(_ texts: String...) throws -> WorldCopy {
        let records = try texts.map { text in
            guard case let .object(object) = try parser.parse(text), let record = Record(object) else {
                throw JSONParseError.syntax(offset: 0)
            }
            
            return record
        }
        
        return WorldCopy(records: records)
    }
    
    private func span(_ text: String) throws -> Span? {
        let reader = FormReader()
        
        return Span(Field(value: try parser.parse(text), pointer: JSONPointer()), reader: reader)
    }
    
    private func reason(
        _ id: String,
        _ field: String,
        _ problem: ShapeProblem,
        branch: ReasonBranch = .unwritten
    ) -> ShapeReason {
        ShapeReason(id: id, file: "records/\(id)", field: field, problem: problem, branch: branch)
    }
}
