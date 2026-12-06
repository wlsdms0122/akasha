//
//  StageTimeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The constraints of stages and personal time, solved by the time phase that reads them.
@Suite("Stage Time Reader Tests")
struct StageTimeReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    private static let ends = #"{"kind": "exists", "entity": "mara", "ends": true}"#
    private static let arrives = #"{"kind": "exists", "entity": "mara", "from": "ev_depart"}"#
    /// Mara is born at hour 0 of year 1, leaves at hour 0 of year 31 and arrives, as old as she left, at hour 0 of
    /// year 5.
    private static let traveller = [
        TimeFixture.calendar,
        mara,
        event("ev_arrive", #""time": \#(hour(5)), "effects": [\#(arrives)]"#),
        event("ev_birth", #""time": \#(hour(1)), "effects": [\#(born)]"#),
        event("ev_depart", #""time": \#(hour(31)), "effects": [\#(ends)]"#)
    ]
    /// The traveller, who lives ten years on the way back.
    private static let slowTraveller = [
        TimeFixture.calendar,
        mara,
        event("ev_arrive", #"""
            "time": \#(hour(5)),
            "effects": [{"kind": "exists", "entity": "mara", "from": "ev_depart", "lived": {"year": 10}}]
            """#),
        event("ev_birth", #""time": \#(hour(1)), "effects": [\#(born)]"#),
        event("ev_depart", #""time": \#(hour(31)), "effects": [\#(ends)]"#),
        event("ev_q", #""time": \#(hour(7, 12))"#)
    ]
    
    /// Mara is born at hour 0 of year 1 and splits at hour 0 of year 10 into a stage that goes on as she was and one
    /// that lives ten years on the way; both stop at hour 0 of year 15, and one stage goes on from the two.
    private static let merger = [
        TimeFixture.calendar,
        mara,
        event("ev_birth", #""time": \#(hour(1)), "effects": [\#(born)]"#),
        event("ev_part", #""time": \#(hour(10)), "effects": [\#(stops("ev_birth"))]"#),
        event("ev_north", #"""
            "time": \#(hour(10)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_part"}]
            """#),
        event("ev_south", #"""
            "time": \#(hour(10)),
            "effects": [{"kind": "exists", "entity": "mara", "from": ["ev_part"], "lived": {"year": 10}}]
            """#),
        event("ev_north_end", #""time": \#(hour(15)), "effects": [\#(stops("ev_north"))]"#),
        event("ev_south_end", #""time": \#(hour(15)), "effects": [\#(stops("ev_south"))]"#),
        event("ev_merge", #"""
            "time": \#(hour(15)),
            "effects": [{"kind": "exists", "entity": "mara", "from": ["ev_south_end", "ev_north_end"]}]
            """#),
        event("ev_q", #""time": \#(hour(20, 12))"#)
    ]
    /// Stages that each continue the other: the stage begun at hour 0 of year 5 goes on from the stop at hour 0 of year
    /// 8 of the stage it began at hour 0 of year 7.
    private static let cycle = [
        TimeFixture.calendar,
        mara,
        event("ev_a", #""time": \#(hour(5)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_s2"}]"#),
        event("ev_s1", #""time": \#(hour(6)), "effects": [\#(stops("ev_a"))]"#),
        event("ev_b", #""time": \#(hour(7)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_s1"}]"#),
        event("ev_s2", #""time": \#(hour(8)), "effects": [\#(stops("ev_b"))]"#)
    ]
    
    /// Mara, born on day 5 of year 1 at an hour not known, on the eve and the day of the 73rd anniversary of that day:
    /// hour 23 of day 4 and hour 0 of day 5 of year 74.
    private static let birthday = [
        mara,
        event("ev_birth", #""time": {"at": {"year": 1, "month": 1, "day": 5}}, "effects": [\#(born)]"#),
        event("ev_birthday", #""time": {"at": {"year": 74, "month": 1, "day": 5, "hour": 0}}"#),
        event("ev_eve", #""time": {"at": {"year": 74, "month": 1, "day": 4, "hour": 23}}"#)
    ]
    /// Mara, born on day 30 of the last month of year 1, at the last hour of the year and at the first of year 2.
    private static let newYear = [
        mara,
        event("ev_birth", #""time": {"at": {"year": 1, "month": 3, "day": 30}}, "effects": [\#(born)]"#),
        event("ev_last", #""time": {"at": {"year": 1, "month": 3, "day": 31, "hour": 23}}"#),
        event("ev_new", #""time": {"at": {"year": 2, "month": 1, "day": 1, "hour": 0}}"#)
    ]
    /// Mara, born on day 20 of year 2 of `cal`, on the last hour before year 2 of `cal_new` starts and at its first.
    private static let shiftedNewYear = [
        TimeFixture.calendar,
        shiftedCalendar,
        mara,
        event("ev_birth", #""time": {"at": {"year": 2, "month": 1, "day": 20}}, "effects": [\#(born)]"#),
        event("ev_last", #""time": {"at": {"year": 2, "month": 1, "day": 31, "hour": 23}}"#),
        event("ev_new", #""time": {"at": {"year": 2, "month": 2, "day": 1, "hour": 0}}"#)
    ]
    /// Years of 90 days of `cal`, the first starting on day 1 of month 2 of year 1 of `cal`, counting ages from 1 at
    /// birth and one more each year.
    private static let shiftedCalendar = #"""
        {"type": "calendar", "id": "cal_new", "units": [{"name": "year"}, {"name": "day", "per": 90}],
         "base": {"calendar": "cal", "unit": "day", "count": 1}, "start": {"year": 1, "month": 2, "day": 1},
         "age": {"unit": "year", "first": 1}}
        """#
    private static let dayAge = ageCalendar(#"{"unit": "day"}"#)
    private static let yearAge = ageCalendar(#"{"unit": "year", "first": 1}"#)
    /// Ages counted in months, whose lengths differ.
    private static let monthAge = ageCalendar(#"{"unit": "month"}"#)
    /// Ages as a calendar's `age` counts them, with the truth they have across the histories.
    private static let ageReadings: [([String], String, Truth)] = [
        ([dayAge] + birthday, age(73, at: #""ev_birthday""#), .true),
        ([TimeFixture.calendar] + birthday, age(73, at: #""ev_birthday""#), .open),
        ([dayAge] + birthday, age(72, at: #""ev_eve""#), .true),
        ([dayAge] + birthday, age(73, at: #""ev_eve""#), .false),
        ([dayAge] + birthday, age(73, at: #"{"at": {"year": 74, "month": 1, "day": 5}}"#), .true),
        ([dayAge] + birthday, age(72, at: #"{"at": {"year": 74, "month": 1, "day": 5}}"#), .false),
        ([yearAge] + newYear, age(1, at: #""ev_last""#), .true),
        ([yearAge] + newYear, age(0, at: #""ev_last""#), .false),
        ([yearAge] + newYear, age(2, at: #""ev_new""#), .true),
        ([yearAge] + newYear, age(1, at: #""ev_new""#), .false),
        ([yearAge] + newYear, age(2, at: #"{"at": {"year": 2}}"#), .true),
        ([yearAge] + newYear, age(1, at: #"{"at": {"year": 2}}"#), .false),
        ([yearAge] + newYear, age(1, at: #"{"at": {"year": 1, "month": 3, "day": 29}}"#), .false),
        (shiftedNewYear, age(1, at: #""ev_last""#, calendar: "cal_new"), .true),
        (shiftedNewYear, age(2, at: #""ev_new""#, calendar: "cal_new"), .true),
        (shiftedNewYear, age(2, at: #""ev_last""#, calendar: "cal_new"), .false),
        (shiftedNewYear, age(0, at: #""ev_new""#), .true),
        ([monthAge] + birthday, age(73, at: #""ev_birthday""#), .undecided)
    ]
    
    /// The ages of Mara's stage at an event's start, `nil` where the calendar's count of ages is not read.
    private static let ageCounts: [([String], String, AgeRange?)] = [
        ([dayAge] + birthday, "ev_birthday", AgeRange(least: 73, most: 73)),
        ([dayAge] + birthday, "ev_eve", AgeRange(least: 72, most: 72)),
        ([TimeFixture.calendar] + birthday, "ev_birthday", AgeRange(least: 72, most: 73)),
        ([yearAge] + newYear, "ev_last", AgeRange(least: 1, most: 1)),
        ([yearAge] + newYear, "ev_new", AgeRange(least: 2, most: 2)),
        ([monthAge] + birthday, "ev_birthday", nil)
    ]
    
    /// Worlds that have a history.
    private static let soundWorlds: [[String]] = [
        merger,
        [
            TimeFixture.calendar,
            mara,
            event("ev_birth", #""time": \#(day(1)), "effects": [\#(born)]"#),
            event("ev_death", #""time": \#(day(5)), "effects": [\#(ends)]"#),
            event("ev_meet", #""time": \#(day(3)), "participants": [{"entity": "mara"}]"#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_birth", #""time": \#(day(1)), "effects": [\#(born)]"#),
            event("ev_death", #"""
                "time": \#(day(5)), "effects": [{"kind": "exists", "entity": "mara", "ends": true, "stage": "ev_birth"}]
                """#)
        ],
        traveller + [event("ev_meet", #""time": \#(hour(3)), "participants": [{"entity": "mara"}]"#)],
        traveller + [event("ev_meet", #""time": \#(hour(40)), "participants": [{"entity": "mara"}]"#)],
        traveller + [
            event("ev_meet", #"""
                "time": \#(hour(6)),
                "participants": [{"entity": "mara", "stage": "ev_birth"}, {"entity": "mara", "stage": "ev_arrive"}]
                """#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_birth", #""time": \#(day(1)), "effects": [\#(born)]"#),
            event("ev_meet", #""time": \#(day(3))"#),
            statement("st", #"{"exists": {"entity": "mara", "at": "ev_meet"}}"#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
            event("ev_meet", #""time": \#(day(1))"#),
            statement("st", #"{"not": {"exists": {"entity": "mara", "at": "ev_meet"}}}"#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
            statement("st", #"{"age": {"entity": "mara", "value": 0, "at": "ev_birth"}}"#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
            statement("st", #"{"age": {"entity": "mara", "value": 0, "at": {"at": {"year": 1}}}}"#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_a", #""time": \#(day(1))"#),
            event("ev_b", #""time": \#(day(2))"#),
            statement("st", #"{"lived": {"entity": "mara", "from": "ev_a", "to": "ev_b", "value": {"day": 1}}}"#)
        ],
        slowTraveller + [statement("st", #"{"age": {"entity": "mara", "value": 42, "at": "ev_q"}}"#)],
        traveller + [
            event("ev_q", #""time": \#(hour(7, 12))"#),
            statement("st", #"{"lived": {"entity": "mara", "from": "ev_birth", "to": "ev_q", "value": {"year": 32}}}"#)
        ],
        returner(deathDay: 20)
    ]
    
    /// Worlds and a point each places exactly, as dates of `cal`: year, month, day, hour.
    private static let placements: [([String], TimePoint, [Int], [Int])] = [
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", ""),
                event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
                statement("st", #"{"age": {"entity": "mara", "value": 10, "at": "ev_a"}}"#)
            ],
            .event("ev_a", .start),
            [11, 1, 3, 0],
            [12, 1, 3, 23]
        ),
        (
            traveller + [
                event("ev_q", ""),
                statement("st", #"{"age": {"entity": "mara", "value": 32, "at": "ev_q"}}"#)
            ],
            .event("ev_q", .start),
            [6, 3, 31, 23],
            [8, 1, 1, 1]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", ""),
                statement("st", #"{"lived": {"entity": "mara", "from": "ev_a", "to": "ev_b", "value": {"day": 2}}}"#)
            ],
            .event("ev_b", .start),
            [1, 1, 3, 0],
            [1, 1, 4, 23]
        ),
        (
            traveller + [
                event("ev_meet", #"""
                    "time": {"at": {"year": 5}}, "participants": [{"entity": "mara", "stage": "ev_arrive"}]
                    """#)
            ],
            .event("ev_meet", .start),
            [5, 1, 1, 0],
            [5, 3, 31, 23]
        )
    ]
    
    /// Worlds without a history, and the ids of the minimal set each is refused with.
    private static let conflicts: [([String], [String])] = [
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_birth", #""time": \#(day(5)), "effects": [\#(born)]"#),
                event("ev_death", #""time": \#(day(2)), "effects": [\#(ends)]"#)
            ],
            ["ev_birth", "ev_death"]
        ),
        (
            traveller + [
                event("ev_meet", #""time": \#(hour(3)), "participants": [{"entity": "mara", "stage": "ev_arrive"}]"#)
            ],
            ["ev_arrive", "ev_meet"]
        ),
        (
            traveller + [
                event("ev_meet", #""time": \#(hour(40)), "participants": [{"entity": "mara", "stage": "ev_birth"}]"#)
            ],
            ["ev_depart", "ev_meet"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": {"at": {"year": 5}}"#),
                event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
                statement("st", #"{"age": {"entity": "mara", "value": 10, "at": "ev_a"}}"#)
            ],
            ["ev_a", "ev_birth", "st"]
        ),
        (
            traveller + [
                event("ev_meet", #""time": \#(hour(7))"#),
                statement("st", #"{"age": {"entity": "mara", "value": 30, "at": "ev_meet"}}"#)
            ],
            ["ev_arrive", "ev_birth", "ev_depart", "ev_meet", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
                statement("st", #"{"not": {"age": {"entity": "mara", "value": 0, "at": "ev_birth"}}}"#)
            ],
            ["st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": \#(day(2))"#),
                statement("st", #"{"lived": {"entity": "mara", "from": "ev_a", "to": "ev_b", "value": {"year": 1}}}"#)
            ],
            ["ev_a", "ev_b", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": \#(day(1))"#),
                statement("st", #"{"not": {"exists": {"entity": "mara", "at": "ev_a"}}}"#)
            ],
            ["st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_birth", #""time": \#(day(3)), "effects": [\#(born)]"#),
                statement("st", #"{"exists": {"entity": "mara", "at": "ev_a"}}"#)
            ],
            ["ev_a", "ev_birth", "st"]
        ),
        (
            // Her later stage is at least 40 at every instant and her first stage never 32, so `ev_q`'s time is not
            // needed.
            slowTraveller + [statement("st", #"{"age": {"entity": "mara", "value": 32, "at": "ev_q"}}"#)],
            ["ev_arrive", "ev_birth", "ev_depart", "st"]
        ),
        (
            traveller + [
                event("ev_q", #""time": \#(hour(7, 12))"#),
                statement("st", #"""
                    {"lived": {"entity": "mara", "from": "ev_birth", "to": "ev_q", "value": {"year": 20}}}
                    """#)
            ],
            ["ev_arrive", "ev_birth", "ev_depart", "ev_q", "st"]
        ),
        (returner(deathDay: 8), ["ev_arrive", "ev_death", "ev_depart"])
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose stages hold every presence, stop and reading has a history", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_birth", .start)) ?? history.range(of: .event("ev_a", .start)) != nil)
    }
    
    @Test("a point lies where stages and personal time place it", arguments: placements)
    func placesPoints(records: [String], point: TimePoint, earliest: [Int], latest: [Int]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let range = try sut.history().timeRange(of: point)
        
        // Then
        #expect(range.earliest == fixture.date(earliest[0], earliest[1], earliest[2], earliest[3]))
        #expect(range.latest == fixture.date(latest[0], latest[1], latest[2], latest[3]))
    }
    
    @Test("a world whose stages leave no history is refused with a minimal conflicting set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("a presence outside every stage is refused with what the rest allows each point")
    func refusesPresenceOutsideEveryStage() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.mara,
            Self.event("ev_birth", #""time": \#(Self.day(5)), "effects": [\#(Self.born)]"#),
            Self.event("ev_meet", #""time": \#(Self.day(2)), "participants": [{"entity": "mara"}]"#)
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "ev_birth",
                constraints: try fixture.object(#"{"/time": \#(Self.day(5)), "/effects/0": \#(Self.born)}"#),
                points: [
                    PointRange(
                        point: .event("ev_birth", .start),
                        allows: TimeRange(earliest: nil, latest: date(1, 2, 23))
                    ),
                    PointRange(point: .event("ev_birth", .end), allows: TimeRange(earliest: nil, latest: nil))
                ]
            ),
            TimeReason(
                id: "ev_meet",
                constraints: try fixture.object(#"{"/time": \#(Self.day(2)), "/participants/0": {"entity": "mara"}}"#),
                points: [
                    PointRange(point: .event("ev_meet", .start), allows: TimeRange(earliest: nil, latest: nil)),
                    PointRange(point: .event("ev_meet", .end), allows: TimeRange(earliest: nil, latest: nil))
                ]
            )
        ]))
    }
    
    @Test("a later stage reads its age along its predecessor, and its start and its predecessor's stop are placed")
    func readsAgeAlongPredecessor() throws {
        // Given
        let question = Self.event("ev_q", #""time": \#(Self.hour(7, 12))"#)
        let sut = TimePhase(canon: try fixture.canon(Self.traveller + [question]))
        
        // When
        let history = try sut.history()
        
        // Then
        let arrival = StageKey(entity: "mara", start: "ev_arrive")
        let first = StageKey(entity: "mara", start: "ev_birth")
        #expect(history.ages(of: arrival, at: .event("ev_q", .start)) == AgeRange(least: 32, most: 32))
        #expect(history.ages(of: first, at: .event("ev_q", .start)) == AgeRange(least: 6, most: 6))
        #expect(history.startRange(of: arrival)?.earliest == fixture.date(5, 1, 1, 0))
        #expect(history.stopRange(of: first)?.latest == fixture.date(31, 1, 1, 0))
        #expect(history.stopRange(of: arrival) == nil)
    }
    
    @Test("a merge's personal time at its start is the greatest of its stops'")
    func readsMergeAlongGreatestStop() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.merger))
        
        // When
        let history = try sut.history()
        
        // Then
        // The side that lived ten years on the way, which a span of ten years lasts up to just below eleven, is 24
        // or 25 at the merge; the other side is 14.
        let merge = StageKey(entity: "mara", start: "ev_merge")
        #expect(history.ages(of: merge, at: .event("ev_q", .start)) == AgeRange(least: 29, most: 30))
        #expect(history.startRange(of: merge)?.earliest == fixture.date(15, 1, 1, 0))
    }
    
    @Test("an age is true, false or open as the calendar's age counts it", arguments: ageReadings)
    func readsCalendarAges(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("an age statement that the calendar's count of ages contradicts leaves no history")
    func refusesAgeAgainstCalendarCount() throws {
        // Given
        let statement = Self.statement("st_young", Self.age(72, at: #""ev_birthday""#))
        let sut = TimePhase(canon: try fixture.canon([Self.dayAge] + Self.birthday + [statement]))
        let completed = TimePhase(canon: try fixture.canon([TimeFixture.calendar] + Self.birthday + [statement]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { _ = try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ["ev_birth", "ev_birthday", "st_young"])
        #expect(throws: Never.self) { _ = try completed.history() }
    }
    
    @Test("a stage's ages count from the start of the granule of the calendar's age unit that holds its origin",
          arguments: ageCounts)
    func countsAgesFromGranuleStart(records: [String], event: String, ages: AgeRange?) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.ages(of: StageKey(entity: "mara", start: "ev_birth"), at: .event(event, .start)) == ages)
    }
    
    @Test("a start from its own descendant leaves no history, whether or not personal time is read", arguments: [
        cycle,
        cycle + [event("ev_sleep", #""time": \#(hour(6)), "participants": [{"entity": "mara", "lived": {"day": 1}}]"#)]
    ])
    func refusesStartFromDescendant(records: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.isEmpty == false)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The fixture's calendar with `age`.
    private static func ageCalendar(_ age: String) -> String {
        #"""
            {"type": "calendar", "id": "cal",
             "units": [{"name": "year"}, {"name": "month", "per": 3}, {"name": "day", "per": [31, 28, 31]},
                       {"name": "hour", "per": 24, "first": 0}],
             "age": \#(age)}
            """#
    }
    
    private static func age(_ value: Int, at moment: String, calendar: String? = nil) -> String {
        let named = calendar.map { #", "calendar": "\#($0)""# } ?? ""
        
        return #"{"age": {"entity": "mara", "value": \#(value), "at": \#(moment)\#(named)}}"#
    }
    
    /// A stop of the stage begun by `stage`.
    private static func stops(_ stage: String) -> String {
        #"{"kind": "exists", "entity": "mara", "ends": true, "stage": "\#(stage)"}"#
    }
    
    /// Mara leaves on day 5 and comes back on day 10; her death, of no stage named, ends one of her two stages.
    private static func returner(deathDay: Int) -> [String] {
        [
            TimeFixture.calendar,
            mara,
            event("ev_arrive", #""time": \#(day(10)), "effects": [\#(arrives)]"#),
            event("ev_birth", #""time": \#(day(1)), "effects": [\#(born)]"#),
            event("ev_death", #""time": \#(day(deathDay)), "effects": [\#(ends)]"#),
            event("ev_depart", #""time": \#(day(5)), "effects": [\#(ends)]"#)
        ]
    }
    
    private static func event(_ id: String, _ fields: String) -> String {
        #"{"type": "event", "id": "\#(id)", "summary": "s"\#(fields.isEmpty ? "" : ", ")\#(fields)}"#
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        #"{"type": "statement", "id": "\#(id)", "holds": \#(proposition)}"#
    }
    
    private static func day(_ day: Int) -> String {
        #"{"at": {"year": 1, "month": 1, "day": \#(day)}}"#
    }
    
    /// An hour of day 1 of a year.
    private static func hour(_ year: Int, _ hour: Int = 0) -> String {
        #"{"at": {"year": \#(year), "month": 1, "day": 1, "hour": \#(hour)}}"#
    }
    
    private func date(_ year: Int, _ day: Int, _ hour: Int) -> JSONObject {
        fixture.date(year, 1, day, hour)
    }
}
