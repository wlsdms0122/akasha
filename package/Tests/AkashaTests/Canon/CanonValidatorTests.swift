//
//  CanonValidatorTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Canon Validator Tests")
struct CanonValidatorTests {
    // MARK: - Property
    /// A reference calendar of two months of 30 and 29 days, a week, parts of its year, months and days, and an era.
    private static let calendar = #"""
        {"type": "calendar", "id": "cal",
         "units": [{"name": "year"}, {"name": "month", "per": 2}, {"name": "day", "per": [30, 29]},
                   {"name": "hour", "per": 24, "first": 0}],
         "cycles": [{"name": "week", "unit": "day", "per": 7, "start": {"year": 1, "month": 1, "day": 1}}],
         "parts": [{"name": "summer", "of": "year", "from": 1, "to": 1},
                   {"name": "last_day", "of": "month", "from": 29, "to": 29},
                   {"name": "night", "of": "day", "from": 21, "to": 3},
                   {"name": "dawn", "of": "day", "from": 5, "to": 6},
                   {"name": "weekend", "of": "week", "from": 6, "to": 7}],
         "eras": [{"name": "new", "start": {"at": {"year": 10}}}]}
        """#
    /// Another calendar whose watch lasts a day of `cal`, so its day lasts four.
    private static let moonCalendar = #"""
        {"type": "calendar", "id": "cal_moon",
         "units": [{"name": "year"}, {"name": "day", "per": 30}, {"name": "watch", "per": 4}],
         "parts": [{"name": "first_watch", "of": "day", "from": 1, "to": 1}],
         "base": {"calendar": "cal", "unit": "day", "count": 1}, "start": {"year": 1, "month": 1, "day": 1}}
        """#
    
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world holding every record type, effect, proposition and time form passes the shape and reference stages")
    func acceptsEveryForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"""
            {"type": "calendar", "id": "cal", "epoch": "the founding",
             "units": [{"name": "year"}, {"name": "month", "per": 12},
                       {"name": "day", "per": [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]},
                       {"name": "hour", "per": 24, "first": 0}],
             "cycles": [{"name": "week", "unit": "day", "per": 7, "start": {"year": 1, "month": 1, "day": 3}}],
             "parts": [{"name": "night", "of": "day", "from": 21, "to": 3},
                       {"name": "dawn", "of": "day", "from": 5, "to": 6},
                       {"name": "daytime", "of": "day", "from": 8, "to": 17}],
             "eras": [{"name": "new", "start": {"after": "ev_birth", "offset": {"year": 1}}}],
             "age": {"unit": "year", "first": 1}}
            """#,
            #"""
            {"type": "calendar", "id": "cal_lunar", "units": [{"name": "year"}, {"name": "day", "per": 354}],
             "base": {"calendar": "cal", "unit": "day", "count": 1}, "start": {"year": 1, "month": 1, "day": 1}}
            """#,
            #"""
            {"type": "recurrence", "id": "rec", "summary": "the fair", "first": {"at": {"year": 2, "month": 3}},
             "every": {"year": 1}, "until": "ev_return", "branches": ["br_a"]}
            """#,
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
             "time": [{"after": "ev_birth", "offset": {"day": 20}, "ordinal": true, "part": "night"},
                      {"before": {"event": "ev_birth", "point": "end"}},
                      {"before": {"event": "ev_birth", "point": "end"},
                       "offset": {"least": {"day": 0}, "most": {"day": 3}}}],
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
                "that": {"not": {"located": {"entity": "mara", "place": "city", "at": "ev_birth"}}}},
               {"kind": "believes", "entity": "mara",
                "that": {"exists": {"entity": "guild", "at": {"part": "night"}}}},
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
             "value": {"calendar": "cal_lunar", "year": 20}}}}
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
             "period": [{"part": "daytime"}]}
            """#,
            #"{"type": "rule", "id": "rl", "text": "magic is rare"}"#,
            #"{"type": "open", "id": "op", "question": "who?", "about": ["mara", "ev_birth"]}"#
        )
        
        // When
        let canon = try sut.shape(copy)
        try sut.reference(canon)
        
        // Then
        #expect(canon.records.count == 22)
        #expect(canon.branches == ["br_a"])
        #expect(canon.record("ev_meeting")?.event?.participants?.map(\.entity) == ["mara", "mara"])
        #expect(canon.record("ev_return")?.event?.effects == [
            .exists(
                entity: "mara",
                change: .laterStart(from: ["ev_meeting"], lived: try span(#"{"year": 1}"#).map { SpanRange($0) })
            )
        ])
        #expect(canon.record("cal")?.calendar?.units.map(\.name) == ["year", "month", "day", "hour"])
        #expect(canon.record("rec")?.recurrence?.branches == ["br_a"])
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
               {"kind": "says", "entity": "x", "that": {"did": {"event": "ev", "role": "r"}}},
               {"kind": "believes", "entity": "x", "that": {"not": {"text": "a"}, "text": "b"}}],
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
            reason("bad", "/summary", .form),
            reason("bad", "/extra", .extra),
            reason("bad", "/duration/day", .form),
            reason("bad", "/end", .form),
            reason("bad", "/time", .form),
            reason("bad", "/effects/0", .form),
            reason("bad", "/effects/1", .form),
            reason("bad", "/effects/2/that/did", .form),
            reason("bad", "/effects/3/that", .form),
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
            """#,
            #"""
            {"type": "statement", "id": "st_g", "holds": {"when": {"point": "ev", "time": {"after": "ev",
             "within": {"day": 2}}}}}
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
            reason("st_f", "/holds/elapsed/value/era", .form),
            reason("st_g", "/holds/when/time/within", .extra)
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
    
    @Test("a route holds branches as an event does, a learns takes way only without ends, and others only true")
    func refusesRouteBranchesWayAndOthers() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"{"type": "route", "id": "rt_a", "a": "p", "b": "q", "travel": {"day": 1}, "branches": []}"#,
            #"{"type": "route", "id": "rt_b", "a": "p", "b": "q", "travel": {"day": 1}, "branches": ["br", "br"]}"#,
            #"""
            {"type": "event", "id": "ev_a", "summary": "a",
             "effects": [{"kind": "learns", "entity": "x", "of": "ev", "way": "a vision", "ends": true}]}
            """#,
            #"{"type": "event", "id": "ev_b", "summary": "b", "others": false}"#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_a", "/effects/0", .form),
            reason("ev_b", "/others", .form),
            reason("rt_a", "/branches", .form),
            reason("rt_b", "/branches/1", .form)
        ]))
    }
    
    @Test("a route's branches, a learns' way and an event's others are read, and a route names only branches")
    func readsRouteBranchesWayAndOthers() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            Self.calendar,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "entity", "id": "inn", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "route", "id": "rt_a", "a": "inn", "b": "keep", "travel": {"day": 1}, "branches": ["br_a"]}"#,
            #"{"type": "route", "id": "rt_b", "a": "inn", "b": "keep", "travel": {"day": 1}, "branches": ["br_c"]}"#,
            #"""
            {"type": "event", "id": "ev_a", "summary": "a", "others": true,
             "effects": [{"kind": "learns", "entity": "mara", "of": "ev_a", "way": "a vision"}]}
            """#
        )
        let canon = try sut.shape(copy)
        
        // When
        let refusal = #expect(throws: StageRefusal<ReferenceReason>.self) { try sut.reference(canon) }
        
        // Then
        #expect(canon.record("rt_a")?.route?.branches == ["br_a"])
        #expect(canon.record("ev_a")?.event?.hasOthers == true)
        #expect(canon.record("ev_a")?.event?.effects == [
            .learns(
                entity: "mara",
                stage: nil,
                learning: .event("ev_a"),
                from: nil,
                way: "a vision",
                ends: false,
                lasts: nil
            )
        ])
        #expect(refusal == StageRefusal(reasons: [
            ReferenceReason(id: "rt_b", field: "/branches/0", target: "br_c", problem: .absent)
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
    
    @Test("a stop may be continued by several froms of its entity, and places within each other form a cycle")
    func acceptsSplitsAndFindsCycles() throws {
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
            reason("here", "/within", .cycle),
            reason("there", "/within", .cycle)
        ]))
    }
    
    @Test("a from that is an empty array or names one event twice is not of its form")
    func refusesFromsNotOfTheirForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"""
            {"type": "event", "id": "ev_a", "summary": "a",
             "effects": [{"kind": "exists", "entity": "mara", "from": []}]}
            """#,
            #"""
            {"type": "event", "id": "ev_b", "summary": "b",
             "effects": [{"kind": "exists", "entity": "mara", "from": ["ev_stop", "ev_stop"]}]}
            """#,
            #"""
            {"type": "event", "id": "ev_c", "summary": "c",
             "effects": [{"kind": "exists", "entity": "mara", "from": ["ev_stop", "ev_other"]}]}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_a", "/effects/0/from", .form),
            reason("ev_b", "/effects/0/from/1", .form)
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
    
    @Test("a calendar holds its units, cycles, parts, eras and age to each other, and start only with base")
    func refusesCalendarsNotOfTheirForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            #"{"type": "calendar", "id": "cal_a", "units": [], "start": "ev"}"#,
            #"""
            {"type": "calendar", "id": "cal_b", "units": [{"name": "year", "per": 1}, {"name": "day"}],
             "base": {"calendar": "cal_c", "unit": "day", "count": 0}}
            """#,
            #"""
            {"type": "calendar", "id": "cal_c",
             "units": [{"name": "year"}, {"name": "month", "per": 2}, {"name": "day", "per": [30, 29]},
                       {"name": "hour", "per": 24, "first": 0}],
             "cycles": [{"name": "week", "unit": "day", "per": 7, "start": {"year": 1, "month": 1, "day": 1}},
                        {"name": "era", "unit": "hour", "per": 6, "start": {"year": 1, "month": 1, "day": 1}},
                        {"name": "fortnight", "unit": "moon", "per": 2, "start": {"year": 1}},
                        {"name": "dekad", "unit": "day", "per": 10, "start": {"month": 1, "day": 1}}],
             "parts": [{"name": "night", "of": "day", "from": 21, "to": 3},
                       {"name": "late", "of": "month", "from": 1, "to": 30},
                       {"name": "week", "of": "hour", "from": 0, "to": 0},
                       {"name": "weekend", "of": "week", "from": 6, "to": 8}],
             "eras": [{"name": "night", "start": {"at": {"year": 1}}}],
             "age": {"unit": "week"}}
            """#,
            #"{"type": "calendar", "id": "cal_d", "units": [{"name": "year"}, {"name": "month", "per": [12]}]}"#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("cal_a", "/units", .form),
            reason("cal_a", "/start", .extra),
            reason("cal_b", "/units/0/per", .extra),
            reason("cal_b", "/units/1/per", .missing),
            reason("cal_b", "/base/count", .form),
            reason("cal_b", "/start", .missing),
            reason("cal_c", "/cycles/1/name", .form),
            reason("cal_c", "/cycles/1/start", .form),
            reason("cal_c", "/cycles/2/unit", .form),
            reason("cal_c", "/cycles/3/start", .form),
            reason("cal_c", "/parts/1/to", .form),
            reason("cal_c", "/parts/2/name", .form),
            reason("cal_c", "/parts/2/of", .form),
            reason("cal_c", "/parts/3/to", .form),
            reason("cal_c", "/eras/0/name", .form),
            reason("cal_c", "/age/unit", .form),
            reason("cal_d", "/units/1/per", .form)
        ]))
    }
    
    @Test("a date and a span are held to the units, counts, cycles and eras of their calendar")
    func holdsDatesAndSpansToTheirCalendar() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            Self.calendar,
            Self.moonCalendar,
            #"""
            {"type": "calendar", "id": "cal_sun", "units": [{"name": "year"}],
             "base": {"calendar": "cal", "unit": "year", "count": 1}, "start": {"month": 1}}
            """#,
            #"""
            {"type": "event", "id": "ev_a", "summary": "a", "time": {"at": {"year": 1, "month": 2, "day": 30}},
             "duration": {"week": 1, "month": 1}}
            """#,
            #"""
            {"type": "event", "id": "ev_b", "summary": "b", "time": {"at": {"year": 1, "day": 3}},
             "duration": {"weekday": 1}}
            """#,
            #"""
            {"type": "event", "id": "ev_c", "summary": "c", "time": {"at": {"month": 3}}, "duration": {"day": -1}}
            """#,
            #"""
            {"type": "event", "id": "ev_d", "summary": "d", "time": {"at": {"era": "old", "year": 1}},
             "end": {"at": {"era": "new", "month": 1}}}
            """#,
            #"{"type": "event", "id": "ev_e", "summary": "e", "time": {"at": {"calendar": "cal", "year": 1}}}"#,
            #"""
            {"type": "event", "id": "ev_ok", "summary": "ok",
             "time": [{"at": {"era": "new", "year": 2, "month": 2, "day": 29}}, {"at": {"day": 30}}],
             "duration": {"week": 1, "day": 2}}
            """#,
            #"""
            {"type": "statement", "id": "st_a", "holds": {"elapsed": {"from": "ev_ok", "to": "ev_ok",
             "value": {"calendar": "cal_moon", "week": 1}}}}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("cal_sun", "/start", .form),
            reason("ev_a", "/time/at/day", .form),
            reason("ev_a", "/duration", .form),
            reason("ev_b", "/time/at", .form),
            reason("ev_b", "/duration/weekday", .extra),
            reason("ev_c", "/time/at/month", .form),
            reason("ev_c", "/duration/day", .form),
            reason("ev_d", "/time/at/era", .form),
            reason("ev_d", "/end/at", .form),
            reason("ev_e", "/time/at", .form),
            reason("st_a", "/holds/elapsed/value/week", .extra)
        ]))
    }
    
    @Test("a part list takes its form's calendar and unit or names another calendar, and ordinal counts from 1")
    func holdsPartListsToTheirForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            Self.calendar,
            Self.moonCalendar,
            #"""
            {"type": "event", "id": "ev_a", "summary": "a", "time": {"after": "ev_b", "offset": {"day": 0},
             "ordinal": true}}
            """#,
            #"""
            {"type": "event", "id": "ev_b", "summary": "b", "time": {"at": {"year": 1, "month": 1},
             "part": "night"}}
            """#,
            #"{"type": "event", "id": "ev_c", "summary": "c", "time": {"part": ["summer", "dawn"]}}"#,
            #"""
            {"type": "event", "id": "ev_d", "summary": "d", "time": {"at": {"year": 1},
             "part": {"calendar": "cal", "part": "summer"}}}
            """#,
            #"""
            {"type": "event", "id": "ev_e", "summary": "e", "time": {"after": "ev_b", "offset": {"day": 1},
             "part": {"calendar": "cal_moon", "part": "first_watch"}}}
            """#,
            #"""
            {"type": "event", "id": "ev_f", "summary": "f", "time": {"at": {"year": 1}, "part": "summer"},
             "end": {"part": "noon"}}
            """#,
            #"""
            {"type": "event", "id": "ev_ok", "summary": "ok",
             "time": [{"part": ["last_day", "night"]},
                      {"after": "ev_b", "offset": {"month": 1},
                       "part": {"calendar": "cal_moon", "part": "first_watch"}},
                      {"after": "ev_b", "offset": {"day": 1}, "ordinal": true, "part": "night"},
                      {"after": "ev_b", "offset": {"week": 1}, "part": "weekend"}]}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_a", "/time", .form),
            reason("ev_b", "/time/part", .form),
            reason("ev_c", "/time/part", .form),
            reason("ev_d", "/time/part", .form),
            reason("ev_e", "/time/part", .form),
            reason("ev_f", "/end/part", .form)
        ]))
    }
    
    @Test("a range holds two spans of one calendar and one unit, ordered from every granule and apart from some")
    func holdsOffsetRangesToTheirForm() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            Self.calendar,
            Self.moonCalendar,
            #"""
            {"type": "event", "id": "ev_a", "summary": "a", "time": {"after": "ev_b", "offset": {"least": {"day": 1}}}}
            """#,
            #"""
            {"type": "event", "id": "ev_b", "summary": "b",
             "time": {"after": "ev_a", "offset": {"least": {"day": 1}, "most": {"day": 1}}}}
            """#,
            #"""
            {"type": "event", "id": "ev_c", "summary": "c",
             "time": {"after": "ev_a", "offset": {"least": {"day": 1}, "most": {"month": 1}}}}
            """#,
            #"""
            {"type": "event", "id": "ev_d", "summary": "d",
             "time": {"after": "ev_a", "offset": {"least": {"day": 3}, "most": {"day": 2}}}}
            """#,
            #"""
            {"type": "event", "id": "ev_e", "summary": "e",
             "time": {"after": "ev_a", "offset": {"least": {"day": 1},
                                                   "most": {"calendar": "cal_moon", "year": 0, "day": 2}}}}
            """#,
            #"""
            {"type": "event", "id": "ev_f", "summary": "f",
             "time": {"after": "ev_a", "offset": {"least": {"month": 1, "day": 30}, "most": {"month": 2, "day": 0}}}}
            """#,
            #"""
            {"type": "event", "id": "ev_g", "summary": "g",
             "time": {"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 2}}, "ordinal": true}}
            """#,
            #"""
            {"type": "event", "id": "ev_ok", "summary": "ok",
             "time": [{"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"month": 1, "day": 2}}},
                      {"after": "ev_a", "offset": {"least": {"month": 1, "day": 3}, "most": {"month": 2, "day": 0}}},
                      {"before": "ev_a", "offset": {"least": {"day": 1}, "most": {"day": 3}}, "ordinal": true,
                       "part": "night"}],
             "duration": {"least": {"hour": 1}, "most": {"day": 1, "hour": 0}}}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_a", "/time/offset/most", .missing),
            reason("ev_b", "/time/offset", .form),
            reason("ev_c", "/time/offset", .form),
            reason("ev_d", "/time/offset", .form),
            reason("ev_e", "/time/offset", .form),
            reason("ev_f", "/time/offset", .form),
            reason("ev_g", "/time", .form)
        ]))
    }
    
    @Test("a world holds at most one calendar without base, and one where a record needs it, named at its first value")
    func countsReferenceCalendars() throws {
        // Given
        let sut = CanonValidator()
        let anchored = [
            #"{"type": "event", "id": "ev_a", "summary": "s"}"#,
            #"{"type": "event", "id": "ev_b", "summary": "s", "time": {"after": {"event": "ev_a", "point": "end"}}}"#,
            #"{"type": "statement", "id": "st_a", "holds": {"when": {"point": "ev_b", "time": {"before": "ev_a"}}}}"#
        ]
        let needing = [
            #"{"type": "event", "id": "ev_c", "summary": "s", "time": {"at": {"day": 1}, "part": "night"}}"#,
            #"""
            {"type": "event", "id": "ev_d", "summary": "s", "duration": {"day": 1},
             "time": [{"after": "ev_a"}, {"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 2}}}]}
            """#,
            #"""
            {"type": "event", "id": "ev_e", "summary": "s",
             "time": [{"after": "ev_a"}, {"before": "ev_b", "offset": {"day": 1}, "part": "night"}]}
            """#,
            #"{"type": "event", "id": "ev_f", "summary": "s", "time": {"part": "night"}}"#,
            #"""
            {"type": "statement", "id": "st_b", "holds": {"not": {"age": {"entity": "en", "value": 5, "at": "ev_a"}}}}
            """#
        ]
        let calendars = [
            #"{"type": "calendar", "id": "cal_a", "units": [{"name": "day"}]}"#,
            #"{"type": "calendar", "id": "cal_b", "units": [{"name": "day"}]}"#
        ]
        
        // When
        let accepted = try sut.shape(try world(anchored))
        let neededRefusal = #expect(throws: StageRefusal<ShapeReason>.self) {
            try sut.shape(try world(anchored + needing))
        }
        let doubledRefusal = #expect(throws: StageRefusal<ShapeReason>.self) {
            try sut.shape(try world(anchored + calendars))
        }
        
        // Then
        #expect(accepted.records.count == 3)
        #expect(neededRefusal == StageRefusal(reasons: [
            reason("ev_c", "/time/at", .count),
            reason("ev_d", "/duration", .count),
            reason("ev_e", "/time/1/offset", .count),
            reason("ev_f", "/time/part", .count),
            reason("st_b", "/holds/not", .count)
        ]))
        #expect(doubledRefusal == StageRefusal(reasons: [
            reason("cal_a", "", .count),
            reason("cal_b", "", .count)
        ]))
    }
    
    @Test("a base names a unit of one length of its calendar and forms no cycle between calendars")
    func refusesBases() throws {
        // Given
        let sut = CanonValidator()
        let start = #""start": {"year": 1}"#
        let copy = try world(
            Self.calendar,
            #"""
            {"type": "calendar", "id": "cal_x", "units": [{"name": "day"}],
             "base": {"calendar": "cal_y", "unit": "day", "count": 1}, \#(start)}
            """#,
            #"""
            {"type": "calendar", "id": "cal_y", "units": [{"name": "day"}],
             "base": {"calendar": "cal_x", "unit": "day", "count": 1}, \#(start)}
            """#,
            #"""
            {"type": "calendar", "id": "cal_z", "units": [{"name": "moon"}],
             "base": {"calendar": "cal", "unit": "month", "count": 1}, \#(start)}
            """#,
            #"""
            {"type": "calendar", "id": "cal_w", "units": [{"name": "span"}],
             "base": {"calendar": "cal", "unit": "week", "count": 1}, \#(start)}
            """#,
            #"""
            {"type": "calendar", "id": "cal_v", "units": [{"name": "day"}],
             "base": {"calendar": "cal_x", "unit": "day", "count": 2}, \#(start)}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("cal_w", "/base/unit", .form),
            reason("cal_x", "/base/calendar", .cycle),
            reason("cal_y", "/base/calendar", .cycle),
            reason("cal_z", "/base/unit", .form)
        ]))
    }
    
    @Test("a recurrence has a summary, a first time of whole dates and a span to repeat by")
    func readsRecurrences() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            Self.calendar,
            #"{"type": "recurrence", "id": "rec_a", "every": {"year": 1}, "until": 1, "note": "x"}"#,
            #"""
            {"type": "recurrence", "id": "rec_b", "summary": "the fair", "first": {"at": {"month": 1}},
             "every": {"year": 1}, "branches": []}
            """#,
            #"""
            {"type": "recurrence", "id": "rec_c", "summary": "the fair", "first": {"at": {"month": 1}},
             "every": {"year": 1}}
            """#
        )
        
        // When
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(copy) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            reason("rec_a", "/summary", .missing),
            reason("rec_a", "/first", .missing),
            reason("rec_a", "/until", .form),
            reason("rec_a", "/note", .extra),
            reason("rec_b", "/branches", .form),
            reason("rec_c", "/first/at", .form)
        ]))
    }
    
    @Test("an occurrence names a recurrence that holds in every branch the event holds in")
    func refusesOccurrencesOutsideTheirRecurrence() throws {
        // Given
        let sut = CanonValidator()
        let copy = try world(
            Self.calendar,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            #"""
            {"type": "recurrence", "id": "rec", "summary": "the fair", "first": {"at": {"year": 2}},
             "every": {"year": 1}, "branches": ["br_a"]}
            """#,
            #"{"type": "event", "id": "ev_a", "summary": "a", "occurrence_of": "rec", "branches": ["br_a"]}"#,
            #"{"type": "event", "id": "ev_b", "summary": "b", "occurrence_of": "rec"}"#,
            #"{"type": "event", "id": "ev_c", "summary": "c", "occurrence_of": "ev_a"}"#
        )
        let canon = try sut.shape(copy)
        
        // When
        let refusal = #expect(throws: StageRefusal<ReferenceReason>.self) { try sut.reference(canon) }
        
        // Then
        #expect(refusal == StageRefusal(reasons: [
            ReferenceReason(id: "ev_b", field: "/occurrence_of", target: "rec", problem: .mismatch),
            ReferenceReason(id: "ev_c", field: "/occurrence_of", target: "ev_a", problem: .mismatch)
        ]))
    }
    
    @Test("a relation's value is read on an effect, an entity's relations entry and a fluent, and null refuses at each")
    func readsRelationValues() throws {
        // Given
        let sut = CanonValidator()
        let valued = try world(
            #"{"type": "entity", "id": "kain", "kind": "person"}"#,
            #"""
            {"type": "entity", "id": "lia", "kind": "person",
             "relations": [{"relation": "calls", "b": "kain", "value": "nunim"}]}
            """#,
            #"""
            {"type": "event", "id": "ev", "summary": "s",
             "effects": [{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": {"form": "name"}}]}
            """#,
            #"""
            {"type": "statement", "id": "st",
             "holds": {"fluent": {"relation": {"a": "lia", "relation": "calls", "b": "kain", "value": false}},
                       "at": "ev"}}
            """#
        )
        let nulls = try world(
            #"""
            {"type": "entity", "id": "mira", "kind": "person",
             "relations": [{"relation": "r", "b": "x", "value": null}]}
            """#,
            #"""
            {"type": "event", "id": "ev_null", "summary": "s",
             "effects": [{"kind": "relation", "a": "x", "relation": "r", "b": "y", "value": null}]}
            """#,
            #"""
            {"type": "statement", "id": "st_null",
             "holds": {"fluent": {"relation": {"a": "x", "relation": "r", "b": "y", "value": null}}, "at": "ev"}}
            """#
        )
        
        // When
        let canon = try sut.shape(valued)
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(nulls) }
        
        // Then
        let name = JSONValue.object(JSONObject(distinct: [JSONMember(name: "form", value: .string("name"))]))
        #expect(canon.record("lia")?.entity?.fluents(of: "lia") == [
            .relation(entity: "lia", relation: "calls", counterpart: "kain", value: .string("nunim"))
        ])
        #expect(canon.record("ev")?.event?.effects == [
            .relation(
                entity: "lia",
                stage: nil,
                relation: "calls",
                counterpart: "kain",
                value: name,
                ends: false,
                lasts: nil
            )
        ])
        #expect(fluent(of: canon.record("st")?.statement?.holds) == .relation(
            entity: "lia",
            relation: "calls",
            counterpart: "kain",
            value: .bool(false)
        ))
        #expect(refusal == StageRefusal(reasons: [
            reason("mira", "/relations/0/value", .form),
            reason("ev_null", "/effects/0/value", .form),
            reason("st_null", "/holds/fluent/relation/value", .form)
        ]))
    }
    
    @Test("a record's changes at one point leave each fluent they start holding, each later one at fault")
    func refusesConflictingChanges() throws {
        // Given
        let sut = CanonValidator()
        let accepted = try world(
            #"""
            {"type": "entity", "id": "lia", "kind": "person",
             "relations": [{"relation": "calls", "b": "kain", "value": "nunim"},
                           {"relation": "calls", "b": "kain", "value": "nunim"},
                           {"relation": "calls", "b": "oren", "value": "boss"}]}
            """#,
            #"""
            {"type": "event", "id": "ev", "summary": "s",
             "effects": [{"kind": "attribute", "entity": "lia", "key": "coins", "value": 1},
                         {"kind": "attribute", "entity": "lia", "key": "coins", "value": 1.0},
                         {"kind": "attribute", "entity": "lia", "key": "mood", "value": "calm"},
                         {"kind": "attribute", "entity": "lia", "stage": "ev_a", "key": "mood", "value": "angry"},
                         {"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "nunim",
                          "ends": true},
                         {"kind": "relation", "a": "lia", "relation": "calls", "b": "kain"}]}
            """#
        )
        let conflicting = try world(
            #"""
            {"type": "entity", "id": "mira", "kind": "person",
             "relations": [{"relation": "calls", "b": "kain", "value": "nunim"},
                           {"relation": "calls", "b": "kain", "value": "oppa"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_moods", "summary": "s",
             "effects": [{"kind": "attribute", "entity": "lia", "key": "mood", "value": "calm"},
                         {"kind": "attribute", "entity": "lia", "key": "mood", "value": "angry"},
                         {"kind": "attribute", "entity": "lia", "key": "mood", "value": "calm"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_calls", "summary": "s",
             "effects": [{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "nunim"},
                         {"kind": "relation", "a": "lia", "relation": "calls", "b": "kain"}]}
            """#,
            #"""
            {"type": "event", "id": "ev_ends", "summary": "s",
             "effects": [{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "nunim"},
                         {"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "nunim",
                          "ends": true},
                         {"kind": "relation", "a": "lia", "relation": "trusts", "b": "kain", "ends": true},
                         {"kind": "relation", "a": "lia", "relation": "trusts", "b": "kain"}]}
            """#
        )
        
        // When
        let canon = try sut.shape(accepted)
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(conflicting) }
        
        // Then
        #expect(canon.record("ev")?.event?.effects?.count == 6)
        #expect(canon.record("lia")?.entity?.relations?.count == 3)
        #expect(refusal == StageRefusal(reasons: [
            reason("mira", "/relations/1", .form),
            reason("ev_moods", "/effects/1", .form),
            reason("ev_moods", "/effects/2", .form),
            reason("ev_calls", "/effects/1", .form),
            reason("ev_ends", "/effects/1", .form),
            reason("ev_ends", "/effects/3", .form)
        ]))
    }
    
    @Test("an event that starts and stops one knowing or believing at one point is at fault at the later effect")
    func refusesConflictingAttitudes() throws {
        // Given
        let sut = CanonValidator()
        let accepted = try world(
            #"""
            {"type": "event", "id": "ev", "summary": "s",
             "effects": [{"kind": "learns", "entity": "lia", "of": "ev_lantern"},
                         {"kind": "learns", "entity": "lia", "of": "ev_lantern"},
                         {"kind": "learns", "entity": "lia", "stage": "ev_a", "of": "ev_lantern", "ends": true},
                         {"kind": "believes", "entity": "lia", "that": {"did": {"event": "ev_lantern"}},
                          "ends": true},
                         {"kind": "learns", "entity": "lia", "that": {"did": {"event": "ev_lantern"}}},
                         {"kind": "learns", "entity": "lia", "that": {"did": {"entity": "kain", "event": "ev_lantern"}},
                          "ends": true},
                         {"kind": "learns", "entity": "kain", "of": "ev_lantern", "ends": true},
                         {"kind": "believes", "entity": "lia", "that": {"did": {"event": "ev_lantern"}},
                          "ends": true}]}
            """#
        )
        let conflicting = try world(
            #"""
            {"type": "event", "id": "ev_knowing", "summary": "s",
             "effects": [{"kind": "learns", "entity": "lia", "of": "ev_lantern"},
                         {"kind": "learns", "entity": "lia", "of": "ev_lantern", "ends": true},
                         {"kind": "learns", "entity": "lia", "that": {"did": {"event": "ev_lantern"}}, "ends": true},
                         {"kind": "learns", "entity": "lia", "that": {"did": {"event": "ev_lantern"}}}]}
            """#,
            #"""
            {"type": "event", "id": "ev_believing", "summary": "s",
             "effects": [{"kind": "believes", "entity": "lia",
                          "that": {"did": {"event": "ev_lantern", "entity": "kain"}}, "ends": true},
                         {"kind": "believes", "entity": "lia",
                          "that": {"did": {"entity": "kain", "event": "ev_lantern"}}},
                         {"kind": "believes", "entity": "lia",
                          "that": {"did": {"entity": "kain", "event": "ev_lantern"}}}]}
            """#
        )
        
        // When
        let canon = try sut.shape(accepted)
        let refusal = #expect(throws: StageRefusal<ShapeReason>.self) { try sut.shape(conflicting) }
        
        // Then
        #expect(canon.record("ev")?.event?.effects?.count == 8)
        #expect(refusal == StageRefusal(reasons: [
            reason("ev_believing", "/effects/1", .form),
            reason("ev_believing", "/effects/2", .form),
            reason("ev_knowing", "/effects/1", .form),
            reason("ev_knowing", "/effects/3", .form)
        ]))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func world(_ texts: String...) throws -> WorldCopy {
        try world(texts)
    }
    
    private func world(_ texts: [String]) throws -> WorldCopy {
        let records = try texts.map { text in
            guard case let .object(object) = try parser.parse(text), let record = Record(object) else {
                throw JSONParseError.syntax(offset: 0)
            }
            
            return record
        }
        
        return WorldCopy(records: records)
    }
    
    /// The fluent of a `fluent` proposition.
    private func fluent(of proposition: Proposition?) -> Fluent? {
        guard case let .fluent(fluent, _, _) = proposition else { return nil }
        
        return fluent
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
