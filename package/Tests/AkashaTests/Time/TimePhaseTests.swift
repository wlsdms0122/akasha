//
//  TimePhaseTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Time Phase Tests")
struct TimePhaseTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let branch = #"{"type": "branch", "id": "br_a", "summary": "s"}"#
    /// The moon calendar starting at some instant of the morning of day 3, and its first day.
    private static let moonAtMorning = #"""
        {"type": "calendar", "id": "cal_moon",
         "units": [{"name": "year"}, {"name": "day", "per": 30}, {"name": "watch", "per": 4}],
         "base": {"calendar": "cal", "unit": "day", "count": 1},
         "start": {"at": {"year": 1, "month": 1, "day": 3}, "part": "morning"}}
        """#
    private static let moonDay = #"{"calendar": "cal_moon", "year": 1, "day": 1}"#
    
    /// Worlds that have a history, each with the calendars it counts on.
    private static let soundWorlds: [[String]] = [
        [TimeFixture.calendar, event("ev_a", #""time": \#(day(28, month: 2)), "duration": {"day": 1}"#)],
        [
            TimeFixture.calendar,
            mara,
            event("ev_a", #"""
                "time": \#(day(1)), "end": \#(day(5)),
                "participants": [{"entity": "mara", "from": \#(day(2)), "to": \#(day(3))}]
                """#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(31))"#),
            event("ev_b", #""time": [{"after": "ev_a", "offset": {"month": 1}}, \#(day(28, month: 2))]"#)
        ],
        [TimeFixture.calendar, event("ev_a", #""time": [{"part": "night"}, \#(day(2))]"#)],
        [TimeFixture.calendar, event("ev_a", #""time": [{"at": {"day": 31}}, {"at": {"year": 1, "month": 3}}]"#)],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(1))"#),
            event("ev_b", #""time": \#(day(1))"#),
            statement("st", #"{"precedes": {"a": "ev_a", "b": "ev_b"}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": {"at": {"year": 1, "month": 1}}"#),
            statement("st", #"{"not": {"when": {"point": "ev_a", "time": \#(day(1))}}}"#)
        ],
        [
            TimeFixture.calendar,
            branch,
            event("ev_a", #""time": \#(day(1))"#),
            event("ev_b", #""time": \#(day(2))"#),
            statement("st", #"{"in": "br_a", "holds": {"precedes": {"a": "ev_a", "b": "ev_b"}}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(1))"#),
            event("ev_b", #""time": \#(day(3))"#),
            statement("st", #"{"elapsed": {"from": "ev_a", "to": "ev_b", "value": {"day": 2}}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(2))"#),
            event("ev_b", #"""
                "time": [{"before": "ev_a"}, {"before": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}},
                         \#(day(1))]
                """#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(3))"#),
            event("ev_b", #""time": [{"after": "ev_a", "offset": {"week": 1}}, \#(day(10))]"#)
        ],
        [
            TimeFixture.eraCalendar,
            event("ev_a", #""time": [{"at": {"era": "new", "year": 1}}, {"at": {"year": 3}}]"#)
        ],
        [
            TimeFixture.calendar,
            TimeFixture.moonCalendar,
            event("ev_a", #""time": [{"at": {"calendar": "cal_moon", "year": 1, "day": 1}}, \#(day(6))]"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", ""),
            event("ev_b", #""time": [{"after": "ev_a", "offset": {"month": 1, "day": 3}}, \#(day(1, month: 3))]"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", ""),
            event("ev_b", #""time": [{"after": "ev_a", "offset": {"month": 1, "day": 3}}, \#(day(3, month: 2))]"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", ""),
            event("ev_b", #""time": [{"before": "ev_a", "offset": {"month": 1, "day": 0}}, \#(day(28, month: 2))]"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(1))"#),
            event("ev_b", #""time": \#(day(5))"#),
            statement("st", #"{"not": {"when": {"point": "ev_b", "time": {"after": "ev_a", "offset": {"day": 2}}}}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(1))"#),
            event("ev_b", #""time": [{"after": "ev_a", "offset": {"year": 1000}}, {"at": {"year": 1001, "month": 1}}]"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": {"part": "weekend"}"#),
            event("ev_b", #""time": [{"after": "ev_a", "offset": {"day": 1}}, \#(day(7))]"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": {"at": {"year": 1, "month": 1}}"#),
            statement("st", #"{"not": {"when": {"point": "ev_a", "time": {"at": {"day": 28}}}}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": \#(day(31))"#),
            event("ev_b", #""time": \#(day(15, month: 2))"#),
            statement("st", #"{"elapsed": {"from": "ev_a", "to": "ev_b", "value": {"month": 1}}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": {"part": "night"}"#),
            event("ev_b", #"""
                "time": [{"part": "morning"}, {"after": "ev_a"},
                         {"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}}]
                """#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": {"part": "night"}"#),
            event("ev_b", #""time": {"part": "morning"}"#),
            statement("st", #"{"elapsed": {"from": "ev_a", "to": "ev_b", "value": {"day": 0}}}"#)
        ],
        [
            TimeFixture.calendar,
            event("ev_a", #""time": {"part": "morning"}"#),
            event("ev_b", #""time": {"part": "morning"}"#),
            statement("st_order", #"{"precedes": {"a": "ev_a", "b": "ev_b"}}"#),
            statement("st_same", #"{"elapsed": {"from": "ev_a", "to": "ev_b", "value": {"day": 0}}}"#)
        ]
    ]
    
    /// Worlds and where they allow a point, as the dates of its earliest and latest hour.
    private static let placements: [([String], TimePoint, [Int], [Int])] = [
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(31))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"month": 1, "day": 3}}"#)
            ],
            .event("ev_b", .start), [1, 3, 3, 0], [1, 3, 3, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(31, month: 3))"#),
                event("ev_b", #""time": {"before": "ev_a", "offset": {"month": 1, "day": 0}}"#)
            ],
            .event("ev_b", .start), [1, 2, 28, 0], [1, 2, 28, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(10))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"day": 5}, "ordinal": true}"#)
            ],
            .event("ev_b", .start), [1, 1, 14, 0], [1, 1, 14, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(31))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"least": {"month": 1}, "most": {"month": 2}}}"#)
            ],
            .event("ev_b", .start), [1, 2, 1, 0], [1, 3, 31, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(10))"#),
                event("ev_b", #"""
                    "time": {"before": "ev_a", "offset": {"least": {"day": 1}, "most": {"day": 3}}, "ordinal": true}
                    """#)
            ],
            .event("ev_b", .start), [1, 1, 8, 0], [1, 1, 10, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(10))"#),
                event("ev_b", #"""
                    "time": {"after": "ev_a", "offset": {"least": {"day": 1}, "most": {"day": 2}}, "part": "morning"}
                    """#)
            ],
            .event("ev_b", .start), [1, 1, 11, 6], [1, 1, 12, 11]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(31, month: 3))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"day": 1}}"#)
            ],
            .event("ev_b", .start), [2, 1, 1, 0], [2, 1, 1, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"day": 0}, "part": "night"}"#)
            ],
            .event("ev_b", .end), [1, 1, 1, 21], [1, 1, 2, 3]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(5))"#),
                event("ev_b", #"""
                    "time": [{"after": "ev_a"}, {"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}}]
                    """#)
            ],
            .event("ev_b", .start), [1, 1, 5, 0], [1, 1, 6, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(3))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"week": 1}}"#)
            ],
            .event("ev_b", .start), [1, 1, 8, 0], [1, 1, 14, 23]
        ),
        (
            [TimeFixture.calendar, event("ev_a", #""time": [{"part": "weekend"}, {"at": {"year": 1, "month": 1}}]"#)],
            .event("ev_a", .start), [1, 1, 6, 0], [1, 1, 28, 23]
        ),
        (
            [TimeFixture.calendar, event("ev_a", #""time": [{"at": {"month": 2, "day": 28}}, {"at": {"year": 2}}]"#)],
            .event("ev_a", .start), [2, 2, 28, 0], [2, 2, 28, 23]
        ),
        (
            [TimeFixture.calendar, event("ev_a", #""time": [{"at": {"day": 31}}, {"at": {"year": 1}}]"#)],
            .event("ev_a", .start), [1, 1, 31, 0], [1, 3, 31, 23]
        ),
        (
            [TimeFixture.calendar, event("ev_a", #""time": {"at": {"year": 2}, "part": "spring"}"#)],
            .event("ev_a", .start), [2, 1, 1, 0], [2, 1, 31, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": {"at": {"year": 1, "month": 1, "day": 31}, "part": "night"}"#)
            ],
            .event("ev_a", .start), [1, 1, 31, 21], [1, 2, 1, 3]
        ),
        (
            [TimeFixture.eraCalendar, event("ev_a", #""time": {"at": {"era": "new", "year": 2, "month": 1}}"#)],
            .event("ev_a", .start), [4, 1, 1, 0], [4, 1, 31, 23]
        ),
        (
            [
                TimeFixture.calendar,
                TimeFixture.moonCalendar,
                event("ev_a", #""time": {"at": {"calendar": "cal_moon", "year": 1, "day": 2}}"#)
            ],
            .event("ev_a", .start), [1, 1, 7, 0], [1, 1, 10, 23]
        ),
        (
            [
                TimeFixture.calendar,
                TimeFixture.moonCalendar,
                event("ev_a", #"""
                    "time": {"at": {"calendar": "cal_moon", "year": 1, "day": 1},
                             "part": {"calendar": "cal", "part": "night"}}
                    """#)
            ],
            .event("ev_a", .start), [1, 1, 3, 21], [1, 1, 4, 3]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #"""
                    "time": \#(day(1)), "end": \#(day(5)), "participants": [{"entity": "mara", "to": "ev_b"}]
                    """#),
                event("ev_b", #""time": {"after": {"event": "ev_a", "point": "start"}, "offset": {"day": 2}}"#)
            ],
            .entry("ev_a", index: 0, .end), [1, 1, 3, 0], [1, 1, 3, 23]
        ),
        (
            [
                TimeFixture.calendar,
                TimeFixture.moonCalendar,
                event("ev_a", #""time": \#(day(3))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"calendar": "cal_moon", "day": 1}}"#)
            ],
            .event("ev_b", .start), [1, 1, 7, 0], [1, 1, 10, 23]
        ),
        (
            [TimeFixture.calendar, event("ev_a", #""time": [{"at": {"month": 2}}, {"at": {"year": 0}}]"#)],
            .event("ev_a", .end), [0, 2, 1, 0], [0, 2, 28, 23]
        ),
        (
            [
                #"""
                {"type": "calendar", "id": "cal",
                 "units": [{"name": "year"}, {"name": "month", "per": 3}, {"name": "day", "per": [31, 28, 31]},
                           {"name": "hour", "per": 24, "first": 0}],
                 "eras": [{"name": "reign", "start": {"after": "ev_crown", "offset": {"day": 0}}}]}
                """#,
                event("ev_crown", #""time": \#(day(10, month: 2))"#),
                event("ev_a", #""time": {"at": {"era": "reign", "year": 2, "month": 1}}"#)
            ],
            .event("ev_a", .start), [2, 1, 1, 0], [2, 1, 31, 23]
        ),
        (
            [TimeFixture.calendar, moonAtMorning, event("ev_a", #""time": {"at": \#(moonDay)}"#)],
            .event("ev_a", .start), [1, 1, 3, 6], [1, 1, 7, 11]
        ),
        (
            [
                TimeFixture.calendar,
                moonAtMorning,
                event("ev_a", #""time": {"at": \#(moonDay), "part": {"calendar": "cal", "part": "night"}}"#)
            ],
            .event("ev_a", .start), [1, 1, 3, 21], [1, 1, 4, 3]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1)), "end": \#(day(5))"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"day": 2}}"#)
            ],
            .event("ev_b", .start), [1, 1, 7, 0], [1, 1, 7, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(5)), "end": \#(day(9))"#),
                event("ev_b", #""time": {"before": "ev_a", "offset": {"day": 2}}"#)
            ],
            .event("ev_b", .start), [1, 1, 3, 0], [1, 1, 3, 23]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1)), "end": \#(day(5))"#),
                event("ev_b", #"""
                    "time": [{"after": "ev_a"}, {"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}}]
                    """#)
            ],
            .event("ev_b", .start), [1, 1, 5, 0], [1, 1, 6, 23]
        )
    ]
    
    /// Worlds that have no history, and the ids of the records of the minimal conflicting set.
    private static let conflicts: [([String], [String])] = [
        ([TimeFixture.calendar, event("ev_a", #""time": \#(day(2)), "end": \#(day(1))"#)], ["ev_a"]),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1)), "duration": {"day": 2}"#),
                statement("st", #"{"when": {"point": {"event": "ev_a", "point": "end"}, "time": \#(day(2))}}"#)
            ],
            ["ev_a", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": \#(day(1)), "participants": [{"entity": "mara", "from": \#(day(2))}]"#)
            ],
            ["ev_a"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""participants": [{"entity": "mara", "from": \#(day(3)), "to": \#(day(2))}]"#)
            ],
            ["ev_a"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(2))"#),
                event("ev_b", #""time": [{"after": "ev_a"}, \#(day(1))]"#)
            ],
            ["ev_a", "ev_b"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": [{"before": "ev_a"}, \#(day(2))]"#)
            ],
            ["ev_a", "ev_b"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": [{"after": "ev_a", "offset": {"day": 2}}, \#(day(4))]"#)
            ],
            ["ev_a", "ev_b"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #"""
                    "time": [{"after": "ev_a"}, {"after": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}},
                             \#(day(3))]
                    """#)
            ],
            ["ev_a", "ev_b"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(31))"#),
                event("ev_b", #""time": [{"after": "ev_a", "offset": {"month": 1}}, \#(day(1, month: 3))]"#)
            ],
            ["ev_a", "ev_b"]
        ),
        (
            [TimeFixture.calendar, event("ev_a", #""time": [{"at": {"day": 30}}, {"at": {"year": 1, "month": 2}}]"#)],
            ["ev_a"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(4))"#),
                statement("st", #"{"when": {"point": "ev_a", "time": \#(day(5))}}"#)
            ],
            ["ev_a", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(2))"#),
                event("ev_b", #""time": \#(day(1))"#),
                statement("st", #"{"precedes": {"a": "ev_a", "b": "ev_b"}}"#)
            ],
            ["ev_a", "ev_b", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": \#(day(4))"#),
                statement("st", #"{"elapsed": {"from": "ev_a", "to": "ev_b", "value": {"day": 2}}}"#)
            ],
            ["ev_a", "ev_b", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                statement("st", #"{"not": {"when": {"point": "ev_a", "time": {"at": {"year": 1, "month": 1}}}}}"#)
            ],
            ["ev_a", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": \#(day(3))"#),
                statement("st", #"{"not": {"precedes": {"a": "ev_a", "b": "ev_b"}}}"#)
            ],
            ["ev_a", "ev_b", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                branch,
                event("ev_a", #""time": \#(day(1))"#),
                event("ev_b", #""time": \#(day(2))"#),
                statement("st", #"{"in": "br_a", "holds": {"precedes": {"a": "ev_b", "b": "ev_a"}}}"#)
            ],
            ["ev_a", "ev_b", "st"]
        ),
        (
            [
                TimeFixture.eraCalendar,
                event("ev_a", #""time": [{"at": {"era": "new", "year": 1}}, {"at": {"year": 2}}]"#)
            ],
            ["cal", "ev_a"]
        ),
        (
            [
                TimeFixture.calendar,
                TimeFixture.moonCalendar,
                event("ev_a", #""time": [{"at": {"calendar": "cal_moon", "year": 1, "day": 1}}, \#(day(1))]"#)
            ],
            ["cal_moon", "ev_a"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": {"after": "ev_b", "offset": {"day": 1}}"#),
                event("ev_b", #""time": {"after": "ev_a", "offset": {"day": 1}}"#)
            ],
            ["ev_a", "ev_b"]
        ),
        (
            [
                TimeFixture.calendar,
                event("ev_a", #""time": \#(day(28, month: 2))"#),
                statement("st", #"{"not": {"when": {"point": "ev_a", "time": {"at": {"day": 28}}}}}"#)
            ],
            ["ev_a", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #""time": \#(day(1)), "end": \#(day(5))"#),
                event("ev_b", #"""
                    "time": {"after": "ev_a"},
                    "participants": [{"entity": "mara", "from": {"event": "ev_a", "point": "end"}}]
                    """#)
            ],
            ["ev_b"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #"""
                    "time": \#(day(5)), "participants": [{"entity": "mara", "to": {"event": "ev_b", "point": "end"}}]
                    """#),
                event("ev_b", #"""
                    "time": [{"before": "ev_a"},
                             {"before": "ev_a", "offset": {"least": {"day": 0}, "most": {"day": 1}}}]
                    """#)
            ],
            ["ev_a", "ev_b"]
        )
    ]
    
    /// Times whose numbers leave `Int`'s range, which no placement meets.
    private static let overflows = [
        #""time": {"at": {"year": 9007199254740991}}"#,
        #""time": {"at": {"year": -9007199254740991}}"#,
        #""time": {"at": {"year": 1}}, "duration": {"year": 9007199254740991}"#,
        #""time": {"after": "ev_b", "offset": {"year": 9007199254740991}}"#,
        #"""
        "time": [{"before": "ev_b"},
                 {"before": "ev_b", "offset": {"least": {"year": 0}, "most": {"year": 9007199254740991}}}]
        """#
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose constraints some placement meets has a history", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_a", .start)) != nil)
    }
    
    @Test("a point lies where its time forms place it on its calendars", arguments: placements)
    func placesPoints(records: [String], point: TimePoint, earliest: [Int], latest: [Int]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let range = try sut.history().timeRange(of: point)
        
        // Then
        #expect(range.earliest == fixture.date(earliest[0], earliest[1], earliest[2], earliest[3]))
        #expect(range.latest == fixture.date(latest[0], latest[1], latest[2], latest[3]))
    }
    
    @Test("a world without a history is refused with the records of a minimal conflicting set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("a number past Int's range admits no history, and only its record is in the set", arguments: overflows)
    func refusesOverflows(fields: String) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.event("ev_a", fields),
            Self.event("ev_b", #""time": \#(Self.day(1))"#)
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ["ev_a"])
    }
    
    @Test("the filter drops a record outside the conflict, and each reason gives what the rest allows its points")
    func refusesWithAMinimalSet() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.event("ev_a", #""time": \#(Self.day(5))"#),
            Self.event("ev_b", #""time": \#(Self.day(3))"#),
            Self.event("ev_c", #""time": {"after": "ev_b", "offset": {"day": 1}}"#),
            Self.statement("st_order", #"{"precedes": {"a": "ev_a", "b": "ev_b"}}"#)
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "ev_a",
                constraints: try fixture.object(#"{"/time": \#(Self.day(5))}"#),
                points: [
                    PointRange(point: .event("ev_a", .start), allows: TimeRange(earliest: nil, latest: nil)),
                    PointRange(point: .event("ev_a", .end), allows: TimeRange(earliest: nil, latest: date(1, 3, 23)))
                ]
            ),
            TimeReason(
                id: "ev_b",
                constraints: try fixture.object(#"{"/time": \#(Self.day(3))}"#),
                points: [
                    PointRange(point: .event("ev_b", .start), allows: TimeRange(earliest: date(1, 5, 0), latest: nil)),
                    PointRange(point: .event("ev_b", .end), allows: TimeRange(earliest: nil, latest: nil))
                ]
            ),
            TimeReason(
                id: "st_order",
                constraints: try fixture.object(#"{"/holds": {"precedes": {"a": "ev_a", "b": "ev_b"}}}"#),
                points: [
                    PointRange(
                        point: .event("ev_a", .end),
                        allows: TimeRange(earliest: date(1, 5, 0), latest: date(1, 5, 23))
                    ),
                    PointRange(
                        point: .event("ev_b", .start),
                        allows: TimeRange(earliest: date(1, 3, 0), latest: date(1, 3, 23))
                    )
                ]
            )
        ]))
    }
    
    @Test("a conflict through another calendar's start names the calendar, and its start's range is its own point")
    func refusesThroughAnotherCalendar() throws {
        // Given
        let moon = #"""
            {"type": "calendar", "id": "cal_moon",
             "units": [{"name": "year"}, {"name": "day", "per": 30}, {"name": "watch", "per": 4}],
             "base": {"calendar": "cal", "unit": "day", "count": 1}, "start": "ev_a"}
            """#
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            moon,
            Self.event("ev_a", #""time": \#(Self.day(3))"#),
            Self.event("ev_b", #""time": {"at": {"calendar": "cal_moon", "year": 1, "day": 2}}"#),
            Self.event("ev_c", #""time": \#(Self.day(4))"#),
            Self.event("ev_d", #""time": {"after": "ev_a"}"#),
            Self.statement("st", #"{"precedes": {"a": "ev_b", "b": "ev_c"}}"#)
        ]))
        let unbounded = TimeRange(earliest: nil, latest: nil)
        let beforeYearOne = TimeRange(earliest: nil, latest: fixture.date(0, 3, 31, 23))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "cal_moon",
                constraints: try fixture.object(#"{"/start": "ev_a"}"#),
                points: [PointRange(point: .calendar("cal_moon", era: nil), allows: beforeYearOne)]
            ),
            TimeReason(
                id: "ev_a",
                constraints: try fixture.object(#"{"/time": \#(Self.day(3))}"#),
                points: [
                    PointRange(point: .event("ev_a", .start), allows: beforeYearOne),
                    PointRange(point: .event("ev_a", .end), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "ev_b",
                constraints: try fixture.object(#"{"/time": {"at": {"calendar": "cal_moon", "year": 1, "day": 2}}}"#),
                points: [
                    PointRange(point: .event("ev_b", .start), allows: unbounded),
                    PointRange(point: .event("ev_b", .end), allows: TimeRange(earliest: nil, latest: date(1, 4, 23)))
                ]
            ),
            TimeReason(
                id: "ev_c",
                constraints: try fixture.object(#"{"/time": \#(Self.day(4))}"#),
                points: [
                    PointRange(point: .event("ev_c", .start), allows: TimeRange(earliest: date(1, 7, 0), latest: nil)),
                    PointRange(point: .event("ev_c", .end), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "st",
                constraints: try fixture.object(#"{"/holds": {"precedes": {"a": "ev_b", "b": "ev_c"}}}"#),
                points: [
                    PointRange(
                        point: .event("ev_b", .end),
                        allows: TimeRange(earliest: date(1, 7, 0), latest: date(1, 11, 23))
                    ),
                    PointRange(
                        point: .event("ev_c", .start),
                        allows: TimeRange(earliest: date(1, 4, 0), latest: date(1, 4, 23))
                    )
                ]
            )
        ]))
    }
    
    @Test("a refusal quotes each participant entry and places the points its from and to name")
    func quotesEntries() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.mara,
            Self.event("ev_a", #"""
                "time": \#(Self.day(1)), "participants": [{"entity": "mara"}, {"entity": "mara", "to": \#(Self.day(2))}]
                """#)
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "ev_a",
                constraints: try fixture.object(#"""
                    {"/time": \#(Self.day(1)), "/participants/0": {"entity": "mara"},
                     "/participants/1": {"entity": "mara", "to": \#(Self.day(2))}}
                    """#),
                points: [
                    PointRange(point: .event("ev_a", .start), allows: TimeRange(earliest: nil, latest: nil)),
                    PointRange(point: .event("ev_a", .end), allows: TimeRange(earliest: nil, latest: nil)),
                    PointRange(point: .entry("ev_a", index: 1, .end), allows: TimeRange(earliest: nil, latest: nil))
                ]
            )
        ]))
    }
    
    @Test("a world whose calendars have no age makes no node or constraint to count ages from")
    func countsAgesWithoutBases() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            Self.mara,
            Self.event("ev_birth", #"""
                "time": {"at": {"year": 1, "month": 1, "day": 1}}, "effects": [{"kind": "exists", "entity": "mara"}]
                """#),
            Self.event("ev_q", #""time": {"at": {"year": 2, "month": 1, "day": 1, "hour": 0}}"#),
            Self.statement("st_a", #"{"age": {"entity": "mara", "value": 1, "at": "ev_q"}}"#),
            Self.statement("st_b", #"{"not": {"age": {"entity": "mara", "value": 5, "at": {"at": {"year": 3}}}}}"#)
        ]
        
        // When
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // Then
        // The counts of the records' own constraints, atoms and nodes, which the reading of ages leaves as they are.
        let atoms = sut.constraints.flatMap { $0.alternatives.flatMap { $0 } }
        let stage = StageKey(entity: "mara", start: "ev_birth")
        #expect(sut.constraints.count == 10)
        #expect(atoms.count == 28)
        #expect(sut.network().nodeCount == 10)
        #expect(try sut.history().ages(of: stage, at: .event("ev_q", .start)) == AgeRange(least: 1, most: 1))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// An event of `fields`, which may be none.
    private static func event(_ id: String, _ fields: String) -> String {
        #"{"type": "event", "id": "\#(id)", "summary": "s"\#(fields.isEmpty ? "" : ", ")\#(fields)}"#
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        #"{"type": "statement", "id": "\#(id)", "holds": \#(proposition)}"#
    }
    
    /// A time form naming a day of year 1.
    private static func day(_ day: Int, month: Int = 1) -> String {
        #"{"at": {"year": 1, "month": \#(month), "day": \#(day)}}"#
    }
    
    /// An hour of year 1, as Akasha writes it.
    private func date(_ month: Int, _ day: Int, _ hour: Int) -> JSONObject {
        fixture.date(1, month, day, hour)
    }
}
