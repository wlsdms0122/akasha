//
//  FitQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Fit Question Tests")
struct FitQuestionTests {
    // MARK: - Property
    /// The meeting starts in day 5 and lasts two hours, and ends no later than the parting starts in day 10.
    private static let meeting = [
        TimeFixture.calendar,
        TimeFixture.event("ev_meet", #"\#(TimeFixture.day(5)), "duration": {"hour": 2}"#),
        TimeFixture.event("ev_part", TimeFixture.day(10)),
        TimeFixture.statement("st_order", #"{"precedes": {"a": "ev_meet", "b": "ev_part"}}"#)
    ]
    
    /// The fair's end is kept in day 3 of month 2 of year 1, and a statement puts its start in month 2 of any year.
    private static let fair = [
        TimeFixture.calendar,
        TimeFixture.event("ev_fair", #""time": {"at": {"year": 1, "month": 2, "day": 3}}"#),
        TimeFixture.statement("st_month", #"{"when": {"point": "ev_fair", "time": {"at": {"month": 2}}}}"#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("with differences alone the end can lie from the start of its kept start's day to the parting's day")
    func answersOneStretch() throws {
        // Given
        let world = try fixture.world(Self.meeting)
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", #"{"event": "ev_meet", "point": "end"}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": {"date": \#(date(day: 5)), "strict": false},
                            "to": {"date": \#(date(day: 11)), "strict": true}}],
             "undecided": []}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a negated time is a choice, which leaves the end two disjoint stretches around day 7")
    func answersDisjointStretches() throws {
        // Given
        let negation = #"""
            {"not": {"when": {"point": {"event": "ev_meet", "point": "end"},
                              "time": {"at": {"year": 1, "month": 1, "day": 7}}}}}
            """#
        let world = try fixture.world(Self.meeting + [TimeFixture.statement("st_not", negation)])
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", #"{"event": "ev_meet", "point": "end"}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": {"date": \#(date(day: 5)), "strict": false},
                            "to": {"date": \#(date(day: 7)), "strict": true}},
                           {"from": {"date": \#(date(day: 8)), "strict": false},
                            "to": {"date": \#(date(day: 11)), "strict": true}}],
             "undecided": []}
            """#)
        #expect(answer == expected)
    }
    
    @Test("the travel check keeps the start three days of road after the stay at the inn on day 1")
    func narrowsByTravel() throws {
        // Given
        let present = #""participants": [{"entity": "mara"}]"#
        let world = try fixture.world([
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "entity", "id": "inn", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            #"{"type": "route", "id": "rt", "a": "inn", "b": "keep", "travel": {"day": 3}}"#,
            TimeFixture.event("ev_inn", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
            TimeFixture.event("ev_keep", #"\#(TimeFixture.day(10)), "place": "keep", \#(present)"#)
        ])
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", #"{"event": "ev_keep", "point": "start"}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": {"date": \#(date(day: 4)), "strict": false},
                            "to": {"date": \#(date(day: 11)), "strict": true}}],
             "undecided": []}
            """#)
        #expect(answer == expected)
    }
    
    @Test("from and to cut the stretch at the start of the first day and the start of the day after the last")
    func clipsToWindow() throws {
        // Given
        let world = try fixture.world(Self.meeting)
        let input = #"""
            {"event": "ev_meet", "point": "end", "from": {"year": 1, "month": 1, "day": 6},
             "to": {"year": 1, "month": 1, "day": 8}}
            """#
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", input, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": {"date": \#(date(day: 6)), "strict": false},
                            "to": {"date": \#(date(day: 9)), "strict": true}}],
             "undecided": []}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a partial date's month is decided by a witness, from the start of month 2 to the end of the kept day 3")
    func decidesPartialDate() throws {
        // Given
        let world = try fixture.world(Self.fair)
        let sut = fixture
        
        // When
        let answer = sut.asked("fit", #"{"event": "ev_fair", "point": "start", "from": {"year": 1}}"#, in: world)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stretches": [{"from": {"date": \#(date(month: 2, day: 1)), "strict": false},
                            "to": {"date": \#(date(month: 2, day: 4)), "strict": true}}],
             "undecided": []}
            """#)
        #expect(answer == expected)
    }
    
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
    
    @Test("a point that is not start or end and a date with an era are not of the form")
    func refusesForm() throws {
        // Given
        let world = try fixture.world(Self.meeting)
        let sut = fixture
        
        // When
        let point = sut.asked("fit", #"{"event": "ev_meet", "point": "middle"}"#, in: world)
        let era = sut.asked("fit", #"{"event": "ev_meet", "point": "end", "to": {"era": "new", "year": 1}}"#, in: world)
        
        // Then
        #expect(point == fixture.refusal([("/point", .form)]))
        #expect(era == fixture.refusal([("/to/era", .extra)]))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Hour 0 of a day of a month of year 1, as an end's date is written.
    private func date(month: Int = 1, day: Int) -> String {
        #"{"year": 1, "month": \#(month), "day": \#(day), "hour": 0}"#
    }
}
