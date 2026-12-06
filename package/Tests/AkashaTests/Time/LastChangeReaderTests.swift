//
//  LastChangeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Last Change Reader Tests")
struct LastChangeReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person", "attributes": {"mood": "content"}}"#
    private static let oren = #"{"type": "entity", "id": "oren", "kind": "person"}"#
    private static let guild = #"{"type": "entity", "id": "guild", "kind": "group"}"#
    private static let membership = #"{"relation": {"a": "oren", "relation": "member", "b": "guild"}}"#
    private static let calm = #"{"attribute": {"entity": "mara", "key": "mood", "value": "calm"}}"#
    private static let joining = #"{"kind": "relation", "a": "oren", "relation": "member", "b": "guild"}"#
    private static let joiningForThreeDays = #"""
        {"kind": "relation", "a": "oren", "relation": "member", "b": "guild", "lasts": {"day": 3}}
        """#
    private static let leaving = #"{"kind": "relation", "a": "oren", "relation": "member", "b": "guild", "ends": true}"#
    
    /// Worlds a statement of fluents conflicts with, and the `fluents` of its reason.
    private static let conflicts: [(records: [String], fluents: String)] = [
        (
            records: [
                mara,
                event("ev_trial", day: 5, effects: [mood("angry")]),
                statement("st", #"{"fluent": \#(calm), "at": {"event": "ev_trial", "point": "end"}}"#)
            ],
            fluents: #"""
                [{"fluent": {"attribute": {"entity": "mara", "key": "mood"}},
                  "at": {"event": "ev_trial", "point": "end"},
                  "by": [{"id": "ev_trial", "field": "/effects/0", "value": \#(mood("angry"))}], "initial": false}]
                """#
        ),
        (
            records: [
                mara,
                event("ev_rumor", day: nil, effects: [mood("afraid")]),
                event("ev_scold", day: 2, effects: [mood("angry")]),
                event("ev_wake", day: 1, effects: [mood("sleepy")]),
                event("ev_meal", day: 4, effects: []),
                statement("st", #"{"not": {"not": {"fluent": \#(calm), "at": "ev_meal"}}}"#)
            ],
            fluents: #"""
                [{"fluent": {"attribute": {"entity": "mara", "key": "mood"}}, "at": "ev_meal",
                  "by": [{"id": "ev_rumor", "field": "/effects/0", "value": \#(mood("afraid"))},
                         {"id": "ev_scold", "field": "/effects/0", "value": \#(mood("angry"))}],
                  "initial": false}]
                """#
        ),
        (
            records: [
                oren,
                guild,
                event("ev_join", day: 1, effects: [joiningForThreeDays]),
                event("ev_feast", day: 10, effects: []),
                statement("st", #"{"fluent": \#(membership), "at": "ev_feast"}"#)
            ],
            fluents: #"""
                [{"fluent": \#(membership), "at": "ev_feast",
                  "by": [{"id": "ev_join", "field": "/effects/0/lasts", "value": {"day": 3}}], "initial": false}]
                """#
        ),
        (
            records: [
                oren,
                guild,
                event("ev_join", day: 1, effects: [joining]),
                event("ev_leave", day: 5, effects: [leaving]),
                event("ev_feast", day: 10, effects: []),
                statement("st", #"{"fluent": \#(membership), "at": "ev_feast"}"#)
            ],
            fluents: #"""
                [{"fluent": \#(membership), "at": "ev_feast",
                  "by": [{"id": "ev_leave", "field": "/effects/0", "value": \#(leaving)}], "initial": false}]
                """#
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a statement's reason names each change that can be the last of a fluent it reads", arguments: conflicts)
    func namesLastChanges(records: [String], fluents: String) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon([TimeFixture.calendar] + records))
        let expected = try fixture.object(#"{"fluents": \#(fluents)}"#)["fluents"]
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let reason = refusal?.reasons.first { $0.id == "st" }
        #expect(reason?.fluents.map { JSONValue.array($0.map(\.json)) } == expected)
    }
    
    @Test("a reason of a record that is not a statement of fluents writes no fluents")
    func writesNoFluentsElsewhere() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.event("ev_a", day: 5, effects: []),
            Self.event("ev_b", day: 3, effects: []),
            Self.statement("st", #"{"precedes": {"a": "ev_a", "b": "ev_b"}}"#)
        ]))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ["ev_a", "ev_b", "st"])
        #expect(refusal?.reasons.allSatisfy { $0.fluents == nil } == true)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// An event on a day of year 1, without `time` where `day` is `nil`, and without `effects` where it has none.
    private static func event(_ id: String, day: Int?, effects: [String]) -> String {
        let time = day.map { #", "time": {"at": {"year": 1, "month": 1, "day": \#($0)}}"# } ?? ""
        let written = effects.isEmpty ? "" : #", "effects": [\#(effects.joined(separator: ", "))]"#
        
        return #"{"type": "event", "id": "\#(id)", "summary": "s"\#(time)\#(written)}"#
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        #"{"type": "statement", "id": "\#(id)", "holds": \#(proposition)}"#
    }
    
    private static func mood(_ value: String) -> String {
        #"{"kind": "attribute", "entity": "mara", "key": "mood", "value": "\#(value)"}"#
    }
}
