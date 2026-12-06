//
//  ChangesQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Changes Question Tests")
struct ChangesQuestionTests {
    // MARK: - Property
    /// Mara is made a general at the start of year 21, becomes Orin's ward at the start of year 22 and stops being it
    /// at the start of year 25; she calls him "uncle" from the start of year 23 and "father" from the start of year 24.
    private static let world = QuestionFixture.world + [
        #"{"type": "entity", "id": "orin", "kind": "person"}"#,
        TimeFixture.event("ev_crown", TimeFixture.year(21) + #"""
            , "effects": [{"kind": "attribute", "entity": "mara", "key": "rank", "value": "general"}]
            """#),
        TimeFixture.event("ev_ward", TimeFixture.year(22) + #"""
            , "effects": [{"kind": "relation", "a": "mara", "relation": "ward", "b": "orin"}]
            """#),
        TimeFixture.event("ev_unward", TimeFixture.year(25) + #"""
            , "effects": [{"kind": "relation", "a": "mara", "relation": "ward", "b": "orin", "ends": true}]
            """#),
        TimeFixture.event("ev_uncle", TimeFixture.year(23) + #"""
            , "effects": [{"kind": "relation", "a": "mara", "relation": "calls", "b": "orin", "value": "uncle"}]
            """#),
        TimeFixture.event("ev_father", TimeFixture.year(24) + #"""
            , "effects": [{"kind": "relation", "a": "mara", "relation": "calls", "b": "orin", "value": "father"}]
            """#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an attribute pattern without value lists each change of its key with the range, ages and time lived")
    func answersAttribute() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = ChangesQuestion(try fixture.input(#"{"fluent": {"attribute": {"key": "rank"}}}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"changes": [{"event": "ev_crown",
                          "fluent": {"attribute": {"entity": "mara", "key": "rank", "value": "general"}},
                          "change": "start", "range": \#(Self.range(21)), "ages": {"least": 19, "most": 20},
                          "lived": \#(Self.length(20 * 2160))}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a relation pattern lists its starts and its stops by event")
    func answersRelation() throws {
        // Given
        let world = try fixture.world(Self.world)
        let input = #"{"fluent": {"relation": {"a": "mara", "relation": "ward"}}}"#
        let sut = ChangesQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let fluent = #"{"relation": {"a": "mara", "relation": "ward", "b": "orin"}}"#
        let expected = try fixture.expected(#"""
            {"changes": [{"event": "ev_unward", "fluent": \#(fluent), "change": "stop", "range": \#(Self.range(25)),
                          "ages": {"least": 23, "most": 24}, "lived": \#(Self.length(24 * 2160))},
                         {"event": "ev_ward", "fluent": \#(fluent), "change": "start", "range": \#(Self.range(22)),
                          "ages": {"least": 20, "most": 21}, "lived": \#(Self.length(21 * 2160))}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a relation pattern with value lists the starts of that value alone, each fluent written with its value")
    func answersRelationValue() throws {
        // Given
        let world = try fixture.world(Self.world)
        let input = #"{"fluent": {"relation": {"relation": "calls", "value": "uncle"}}}"#
        let sut = ChangesQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        // The start of "father" stops "uncle", and a stop of another value is no entry.
        let fluent = #"{"relation": {"a": "mara", "relation": "calls", "b": "orin", "value": "uncle"}}"#
        let expected = try fixture.expected(#"""
            {"changes": [{"event": "ev_uncle", "fluent": \#(fluent), "change": "start", "range": \#(Self.range(23)),
                          "ages": {"least": 21, "most": 22}, "lived": \#(Self.length(22 * 2160))}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a pattern with both forms, naming an event, or with a relation value of null, refuses")
    func refusesPattern() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = fixture
        
        // When
        let both = sut.asked(
            "changes",
            #"{"fluent": {"attribute": {"key": "rank"}, "relation": {"relation": "ward"}}}"#,
            in: world
        )
        let event = sut.asked("changes", #"{"fluent": {"relation": {"relation": "ward", "b": "ev_ward"}}}"#, in: world)
        let null = sut.asked("changes", #"{"fluent": {"relation": {"relation": "calls", "value": null}}}"#, in: world)
        
        // Then
        #expect(both == fixture.refusal([("/fluent", .form)]))
        #expect(event == fixture.refusal([("/fluent/relation/b", .mismatch)]))
        #expect(null == fixture.refusal([("/fluent/relation/value", .form)]))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The range of the start of a year, whose events are instants.
    private static func range(_ year: Int) -> String {
        let hour = #"{"year": \#(year), "month": 1, "day": 1, "hour": 0}"#
        
        return #"{"earliest": \#(hour), "latest": \#(hour)}"#
    }
    
    /// The time lived between two hours, each a granule an instant lies anywhere in.
    private static func length(_ hours: Int) -> String {
        #"{"least": {"value": \#(hours - 1), "strict": true}, "most": {"value": \#(hours + 1), "strict": true}}"#
    }
}
