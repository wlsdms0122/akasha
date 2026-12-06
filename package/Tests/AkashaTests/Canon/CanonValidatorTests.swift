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
    
    private let parser = JSONParser()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world holding every record type, effect, proposition and time form is read into its canon")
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
    
    @Test("a route's branches, a learns' way and an event's others are read")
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
            #"""
            {"type": "event", "id": "ev_a", "summary": "a", "others": true,
             "effects": [{"kind": "learns", "entity": "mara", "of": "ev_a", "way": "a vision"}]}
            """#
        )
        
        // When
        let canon = try sut.shape(copy)
        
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
    }
    
    @Test("a relation's value is read on an effect, an entity's relations entry and a fluent")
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
        // When
        let canon = try sut.shape(valued)
        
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
        let refusal = #expect(throws: PhaseRefusal<ShapeReason>.self) { try sut.shape(conflicting) }
        
        // Then
        #expect(canon.record("ev")?.event?.effects?.count == 8)
        #expect(refusal == PhaseRefusal(reasons: [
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
