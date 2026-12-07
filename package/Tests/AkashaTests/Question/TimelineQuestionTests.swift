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
        {"id": "ev_feast", "range": {"earliest": \#(feast), "latest": \#(feast)}, "picked": "true"}
        """#
    private static let wanderRange = #"""
        {"earliest": {"year": 11, "month": 1, "day": 1, "hour": 0},
         "latest": {"year": 11, "month": 3, "day": 31, "hour": 23}}
        """#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("an event whose pick a search stopped at its limit leaves undecided is listed with that truth")
    func listsUndecided() throws {
        // Given
        let canon = try TimeFixture().canon(Self.world)
        let stage = TimePhase(canon: canon)
        let world = WorldHistory(canon: canon, history: try stage.history(), supervaluation: stage.supervaluation())
        let input = #"{"select": {"during": {"at": {"year": 11, "month": 2}}}}"#
        let sut = TimelineQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try ResourceLimits.$current.withValue(ResourceLimits([.visits: 1])) { try fixture.answer(of: sut) }
        
        // Then
        let wander = #"{"id": "ev_wander", "range": \#(Self.wanderRange), "picked": "undecided"}"#
        let expected = try fixture.expected(#"{"events": [\#(Self.feastEntry), \#(wander)]}"#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
