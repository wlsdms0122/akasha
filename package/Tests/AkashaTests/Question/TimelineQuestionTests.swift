//
//  TimelineQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Timeline Question Tests")
struct TimelineQuestionTests {
    // MARK: - Property
    /// A wandering at the inn somewhere in year 11, whose start may or may not lie in month 2 of year 11.
    private static let world = QuestionFixture.world + [
        TimeFixture.event("ev_wander", #""time": {"at": {"year": 11}}, "place": "inn""#)
    ]
    private static let feast = #"{"year": 11, "month": 2, "day": 1, "hour": 0}"#
    private static let feastEntry = #"""
        {"id": "ev_feast", "range": {"earliest": \#(feast), "latest": \#(feast)}, "truth": "true"}
        """#
    private static let wanderRange = #"""
        {"earliest": {"year": 11, "month": 1, "day": 1, "hour": 0},
         "latest": {"year": 11, "month": 3, "day": 31, "hour": 23}}
        """#
    private static let year = #"{"year": 1, "month": 1, "day": 1, "hour": 0}"#
    private static let death = #"{"year": 30, "month": 1, "day": 1, "hour": 0}"#
    private static let cases = [
        (
            #"{"entity": "mara"}"#,
            #"""
            {"events": [{"id": "ev_birth", "range": {"earliest": \#(year), "latest": \#(year)}, "truth": "true"},
                        \#(feastEntry),
                        {"id": "ev_death", "range": {"earliest": \#(death), "latest": \#(death)}, "truth": "true"}]}
            """#
        ),
        (
            #"{"place": "city"}"#,
            #"{"events": [\#(feastEntry), {"id": "ev_wander", "range": \#(wanderRange), "truth": "true"}]}"#
        ),
        (
            #"{"during": {"at": {"year": 11, "month": 2}}}"#,
            #"{"events": [\#(feastEntry), {"id": "ev_wander", "range": \#(wanderRange), "truth": "open"}]}"#
        ),
        (
            #"{"entity": "mara", "place": "inn", "during": {"at": {"year": 11, "month": 2}}}"#,
            #"{"events": [\#(feastEntry)]}"#
        )
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each given field picks events, and during leaves open an event that may start outside it", arguments: cases)
    func answersEvents(input: String, events: String) throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = TimelineQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(events)
        #expect(answer == expected)
    }
    
    @Test("an event whose truth a search cut at its limit leaves undecided is listed with that truth")
    func listsUndecided() throws {
        // Given
        let canon = try TimeFixture().canon(Self.world)
        let stage = TimeStage(canon: canon, visitLimit: 1)
        let world = WorldHistory(
            canon: canon,
            history: try stage.history(),
            supervaluation: stage.supervaluation(),
            visitLimit: 1
        )
        let sut = TimelineQuestion(try fixture.input(#"{"during": {"at": {"year": 11, "month": 2}}}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let wander = #"{"id": "ev_wander", "range": \#(Self.wanderRange), "truth": "undecided"}"#
        let expected = try fixture.expected(#"{"events": [\#(Self.feastEntry), \#(wander)]}"#)
        #expect(answer == expected)
    }
    
    @Test("an input with none of the three fields, and a person given as the place, refuse")
    func refusesInput() throws {
        // Given
        let world = try fixture.world(Self.world)
        let sut = fixture
        
        // When
        let empty = sut.asked("timeline", "{}", in: world)
        let person = sut.asked("timeline", #"{"place": "mara"}"#, in: world)
        
        // Then
        #expect(empty == fixture.refusal([("", .form)]))
        #expect(person == fixture.refusal([("/place", .mismatch)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
