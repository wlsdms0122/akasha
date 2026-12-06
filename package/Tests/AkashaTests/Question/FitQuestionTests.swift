//
//  FitQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Fit Question Tests")
struct FitQuestionTests {
    // MARK: - Property
    /// The fair's end is kept in day 3 of month 2 of year 1, and a statement puts its start in month 2 of any year.
    private static let fair = [
        TimeFixture.calendar,
        TimeFixture.event("ev_fair", #""time": {"at": {"year": 1, "month": 2, "day": 3}}"#),
        TimeFixture.statement("st_month", #"{"when": {"point": "ev_fair", "time": {"at": {"month": 2}}}}"#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("without from the month of an earlier year may hold the point, so the earlier side is undecided")
    func holdsUnboundedSideUndecided() throws {
        // Given
        let world = try fixture.world(Self.fair)
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", #"{"event": "ev_fair", "point": "start"}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": {"date": \#(date(month: 2, day: 1)), "strict": false},
                            "to": {"date": \#(date(month: 2, day: 4)), "strict": true}}],
             "undecided": [{"from": null, "to": {"date": \#(date(month: 2, day: 1)), "strict": true}}]}
            """#)
        #expect(answer == expected)
    }
    
    /// The witness holds `ev_x` in day 1, which keeps the end in day 4; any instant may hold the start, but the later
    /// side is not told from infinitely many stretches.
    @Test("an offset from an event with no time is answered with undecided sides, not refused as unbounded")
    func answersOffsetWithoutRefusal() throws {
        // Given
        let world = try fixture.world([
            TimeFixture.calendar,
            TimeFixture.event("ev_x", ""),
            TimeFixture.event("ev_a", #""time": {"after": "ev_x", "offset": {"day": 3}}"#)
        ])
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", #"{"event": "ev_a", "point": "start"}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": null, "to": {"date": \#(date(day: 5)), "strict": true}}],
             "undecided": [{"from": {"date": \#(date(day: 5)), "strict": false}, "to": null}]}
            """#)
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Hour 0 of a day of a month of year 1, as an end's date is written.
    private func date(month: Int = 1, day: Int) -> String {
        #"{"year": 1, "month": \#(month), "day": \#(day), "hour": 0}"#
    }
}
