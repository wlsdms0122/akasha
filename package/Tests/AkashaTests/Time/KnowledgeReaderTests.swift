//
//  KnowledgeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The constraints ways of knowing, `knows`, `believes` and what `learns` and `uses` assert make, solved by the time
/// stage.
@Suite("Knowledge Reader Tests")
struct KnowledgeReaderTests {
    // MARK: - Property
    private static let people = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person"}"#,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#
    ]
    private static let osric = #"{"type": "entity", "id": "osric", "kind": "person"}"#
    private static let poison = event("ev_poison", TimeFixture.year(2))
    private static let crowned = #"{"did": {"entity": "kael", "event": "ev_crown"}}"#
    private static let poisoned = #"{"did": {"entity": "osric", "event": "ev_poison"}}"#
    /// Kael is born in year 1, leaves in year 31 and arrives, as old as he left, in year 5; in year 20 of his first
    /// stage he learns of the poisoning of year 2.
    private static let traveller = people + [
        poison,
        event("ev_birth", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "kael"}]"#),
        event(
            "ev_depart",
            #"\#(TimeFixture.year(31)), "effects": [{"kind": "exists", "entity": "kael", "ends": true}]"#
        ),
        event(
            "ev_arrive",
            #"\#(TimeFixture.year(5)), "effects": [{"kind": "exists", "entity": "kael", "from": "ev_depart"}]"#
        ),
        learning("ev_x", year: 20, #""stage": "ev_birth", "of": "ev_poison""#),
        event("ev_late", TimeFixture.year(6))
    ]
    
    /// Worlds that have a history.
    private static let soundWorlds: [[String]] = [
        // A vision says how Kael came to know of the poisoning a year ahead of it.
        people + [
            learning("ev_vision", year: 2, #""of": "ev_poison", "way": "a vision""#),
            event("ev_poison", TimeFixture.year(3))
        ],
        people + [
            learning("ev_vision", year: 2, #""that": {"did": {"event": "ev_poison"}}, "way": "a dream""#),
            event("ev_poison", TimeFixture.year(3))
        ],
        // Mara foresees the poisoning in year 2 and tells Kael in year 3, two years ahead of it.
        people + [
            event("ev_vision", #"""
                \#(TimeFixture.year(2)),
                "effects": [{"kind": "learns", "entity": "mara", "of": "ev_poison", "way": "a vision"}]
                """#),
            learning("ev_tell", year: 3, #""of": "ev_poison", "from": "mara""#),
            event("ev_poison", TimeFixture.year(5))
        ],
        people + [
            event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "kael"}]"#),
            event("ev_late", TimeFixture.year(3)),
            statement("st", knows(at: #""ev_late""#))
        ],
        // Told at the telling, Kael knows from its end and need not know at its start.
        people + [
            poison,
            learning("ev_tell", year: 3, #""of": "ev_poison", "from": "mara""#),
            statement("st_a", knows(at: #"{"event": "ev_tell", "point": "end"}"#)),
            statement("st_b", #"{"not": \#(knows(at: #""ev_tell""#))}"#)
        ],
        // Kael tells Mara in year 3 and learns himself only in year 5, so he came to know by no recorded way.
        people + [
            poison,
            event("ev_tell", #"""
                \#(TimeFixture.year(3)),
                "effects": [{"kind": "learns", "entity": "mara", "of": "ev_poison", "from": "kael"}]
                """#),
            learning("ev_learn", year: 5, #""of": "ev_poison""#),
            statement("st", knows(at: #""ev_tell""#))
        ],
        people + [
            event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "kael"}]"#),
            learning("ev_forget", year: 3, #""of": "ev_poison", "ends": true"#),
            event("ev_mid", TimeFixture.year(4)),
            learning("ev_relearn", year: 5, #""of": "ev_poison""#),
            event("ev_late", TimeFixture.year(6)),
            statement("st_a", #"{"not": \#(knows(at: #""ev_mid""#))}"#),
            statement("st_b", knows(at: #""ev_late""#))
        ],
        people + [
            event("ev_crown", #"\#(TimeFixture.year(2)), "public": true"#),
            event("ev_late", TimeFixture.year(3)),
            statement("st", #"{"knows": {"entity": "kael", "event": "ev_crown", "at": "ev_late"}}"#)
        ],
        // In year 6 the later stage has lived 31 years, past the 19 of the first stage's learning.
        traveller + [statement("st", knows(stage: "ev_arrive", at: #""ev_late""#))],
        people + [
            poison,
            learning("ev_learn", year: 3, #""of": {"during": {"at": {"year": 2}}}"#),
            event("ev_late", TimeFixture.year(4)),
            statement("st", knows(at: #""ev_late""#))
        ],
        people + [
            learning("ev_rumor", year: 2, #""that": {"text": "x"}"#),
            event("ev_late", TimeFixture.year(3)),
            statement("st", #"{"knows": {"entity": "kael", "that": {"text": "x"}, "at": "ev_late"}}"#)
        ],
        people + [
            believing("ev_omen", year: 2, ends: false),
            event("ev_late", TimeFixture.year(3)),
            statement("st", believes(at: "ev_late"))
        ],
        // Kael believes x, which is false, and a prophecy of a crowning three years before it.
        people + [
            believing("ev_omen", year: 2, ends: false),
            event("ev_prophecy", #"""
                \#(TimeFixture.year(2)),
                "effects": [{"kind": "believes", "entity": "kael", "claim": \#(crowned)}]
                """#),
            event("ev_late", TimeFixture.year(3)),
            event("ev_crown", TimeFixture.year(5)),
            statement("st_a", #"{"not": {"text": "x"}}"#),
            statement("st_b", believes(at: "ev_late")),
            statement("st_c", #"{"believes": {"entity": "kael", "that": \#(crowned), "at": "ev_late"}}"#)
        ],
        people + [
            believing("ev_omen", year: 2, ends: false),
            believing("ev_doubt", year: 3, ends: true),
            event("ev_mid", TimeFixture.year(4)),
            believing("ev_again", year: 5, ends: false),
            event("ev_late", TimeFixture.year(6)),
            statement("st_a", #"{"not": \#(believes(at: "ev_mid"))}"#),
            statement("st_b", believes(at: "ev_late"))
        ],
        // Kael believes in the crowning of year 5 already in year 2, through no recorded way.
        people + [
            event("ev_early", TimeFixture.year(2)),
            event("ev_crown", TimeFixture.year(5)),
            event("ev_prophecy", #"""
                \#(TimeFixture.year(6)),
                "effects": [{"kind": "believes", "entity": "kael", "claim": \#(crowned)}]
                """#),
            statement("st", #"{"believes": {"entity": "kael", "that": \#(crowned), "at": "ev_early"}}"#)
        ],
        // In year 6 the later stage has lived 31 years, past the 19 of the first stage's coming to believe.
        traveller + [
            event("ev_omen", #"""
                \#(TimeFixture.year(20)),
                "effects": [{"kind": "believes", "entity": "kael", "stage": "ev_birth", "claim": {"text": "x"}}]
                """#),
            statement("st", #"""
                {"believes": {"entity": "kael", "stage": "ev_arrive", "that": {"text": "x"}, "at": "ev_late"}}
                """#)
        ],
        // In year 6 the later stage has lived 31 years, past the 19 of the first stage's learning of the crime of
        // year 10, so it may use what it knows before the crime in world time.
        traveller + [
            event("ev_crime", TimeFixture.year(10)),
            learning("ev_y", year: 20, #""stage": "ev_birth", "of": "ev_crime""#),
            event(
                "ev_use",
                #"\#(TimeFixture.year(6)), "uses": [{"entity": "kael", "stage": "ev_arrive", "of": "ev_crime"}]"#
            )
        ],
        // Nobody but Osric and Mara knows who poisoned the well at the funeral, and Mara does.
        people + [
            osric,
            event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "osric"}]"#),
            event("ev_tell", #"""
                \#(TimeFixture.year(3)),
                "effects": [{"kind": "learns", "entity": "mara", "that": \#(poisoned), "from": "osric"}]
                """#),
            event("ev_funeral", TimeFixture.year(4)),
            statement("st_a", #"""
                {"not": {"knows": {"that": \#(poisoned), "at": "ev_funeral", "except": ["mara", "osric"]}}}
                """#),
            statement("st_b", #"{"knows": {"entity": "mara", "that": \#(poisoned), "at": "ev_funeral"}}"#),
            statement("st_c", #"{"knows": {"that": \#(poisoned), "at": "ev_funeral"}}"#)
        ]
    ]
    
    /// Worlds that leave no history, and the ids of their minimal conflicting set.
    private static let conflicts: [([String], [String])] = [
        // Mara tells Kael of the poisoning two years ahead of it, with no way of her own to know it by then.
        (
            people + [
                learning("ev_tell", year: 3, #""of": "ev_poison", "from": "mara""#),
                event("ev_poison", TimeFixture.year(5))
            ],
            ["ev_poison", "ev_tell"]
        ),
        // A vision that Osric poisons, of a poisoning he takes no part in.
        (
            people + [
                osric,
                learning("ev_vision", year: 2, #""that": \#(poisoned), "way": "a vision""#),
                event("ev_poison", TimeFixture.year(3))
            ],
            ["ev_vision"]
        ),
        // Kael knows nothing of the poisoning at the funeral, though he learned of it before.
        (funeral, ["ev_funeral", "ev_learn", "st"]),
        (
            people + [
                learning("ev_learn", year: 2, #""of": "ev_poison""#),
                event("ev_poison", TimeFixture.year(3))
            ],
            ["ev_learn", "ev_poison"]
        ),
        (
            people + [
                event("ev_learn", #"""
                    \#(TimeFixture.year(2)), "effects": [\#(learns(#""that": {"did": {"event": "ev_poison"}}"#))]
                    """#),
                event("ev_poison", TimeFixture.year(3))
            ],
            ["ev_learn", "ev_poison"]
        ),
        (
            people + [
                learning("ev_learn", year: 2, #""that": {"text": "x"}"#),
                statement("st", #"{"not": {"text": "x"}}"#)
            ],
            ["ev_learn", "st"]
        ),
        (
            people + [
                event("ev_use", #"\#(TimeFixture.year(2)), "uses": [{"entity": "kael", "that": {"text": "x"}}]"#),
                statement("st", #"{"not": {"text": "x"}}"#)
            ],
            ["ev_use", "st"]
        ),
        (
            people + [
                event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "kael"}]"#),
                event("ev_late", TimeFixture.year(3)),
                statement("st", #"{"not": \#(knows(at: #""ev_late""#))}"#)
            ],
            ["ev_late", "ev_poison", "st"]
        ),
        // Kael tells of the poisoning before any source, so he knew by then.
        (
            people + [
                poison,
                event("ev_tell", #"""
                    \#(TimeFixture.year(3)),
                    "effects": [{"kind": "learns", "entity": "mara", "of": "ev_poison", "from": "kael"}]
                    """#),
                event("ev_late", TimeFixture.year(4)),
                statement("st", #"{"not": \#(knows(at: #""ev_late""#))}"#)
            ],
            ["ev_late", "ev_tell", "st"]
        ),
        (
            traveller + [statement("st", #"{"not": \#(knows(stage: "ev_arrive", at: #""ev_late""#))}"#)],
            ["ev_arrive", "ev_depart", "ev_late", "ev_x", "st"]
        ),
        (
            people + [
                poison,
                learning("ev_learn", year: 3, #""of": {"during": {"at": {"year": 2}}}"#),
                event("ev_late", TimeFixture.year(4)),
                statement("st", #"{"not": \#(knows(at: #""ev_late""#))}"#)
            ],
            ["ev_late", "ev_learn", "ev_poison", "st"]
        ),
        (
            people + [
                event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "mara"}]"#),
                learning("ev_spy", year: 3, #""of": {"involves": "mara"}"#),
                event("ev_late", TimeFixture.year(4)),
                statement("st", #"{"not": \#(knows(at: #""ev_late""#))}"#)
            ],
            ["ev_late", "ev_poison", "ev_spy", "st"]
        ),
        (
            people + [
                believing("ev_omen", year: 2, ends: false),
                believing("ev_doubt", year: 3, ends: true),
                event("ev_late", TimeFixture.year(4)),
                statement("st", believes(at: "ev_late"))
            ],
            ["ev_doubt", "ev_late", "ev_omen", "st"]
        ),
        (omen, ["ev_late", "ev_omen", "st"]),
        // Kael learns of the poisoning before the funeral, though nobody but Osric and Mara knows of it there.
        (
            people + [
                osric,
                poison,
                learning("ev_learn", year: 3, #""of": "ev_poison""#),
                event("ev_funeral", TimeFixture.year(4)),
                statement("st", #"""
                    {"not": {"knows": {"event": "ev_poison", "at": "ev_funeral", "except": ["mara", "osric"]}}}
                    """#)
            ],
            ["ev_funeral", "ev_learn", "st"]
        ),
        // Kael uses what he knows of the poisoning a year before it, with no statement of his knowing.
        (
            people + [
                event("ev_use", #"\#(TimeFixture.year(1)), "uses": [{"entity": "kael", "of": "ev_poison"}]"#),
                poison
            ],
            ["ev_poison", "ev_use"]
        ),
        // Kael uses that Osric poisoned a year before the poisoning, knowing neither that nor the poisoning by then.
        (
            people + [
                osric,
                event("ev_use", #"\#(TimeFixture.year(1)), "uses": [{"entity": "kael", "that": \#(poisoned)}]"#),
                event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "osric"}]"#)
            ],
            ["ev_poison", "ev_use"]
        ),
        // Somebody knows of the poisoning a year before it.
        (
            people + [
                osric,
                event("ev_early", TimeFixture.year(1)),
                poison,
                statement("st", #"{"knows": {"event": "ev_poison", "at": "ev_early"}}"#)
            ],
            ["ev_early", "ev_poison", "st"]
        )
    ]
    /// Kael comes to believe x in year 2, and a statement says he does not believe it in year 3.
    private static let omen = people + [
        believing("ev_omen", year: 2, ends: false),
        event("ev_late", TimeFixture.year(3)),
        statement("st", #"{"not": \#(believes(at: "ev_late"))}"#)
    ]
    /// Kael learns of the poisoning of year 2 in year 3, and a statement says he knows nothing of it at the funeral of
    /// year 4.
    private static let funeral = people + [
        poison,
        learning("ev_learn", year: 3, #""of": "ev_poison""#),
        event("ev_funeral", TimeFixture.year(4)),
        statement("st", #"{"not": \#(knows(at: #""ev_funeral""#))}"#)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose knowing holds in a history is accepted", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a world whose knowing leaves no history is refused with a minimal set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("knowing nothing at the funeral of what was learned before it is refused whole")
    func refusesFuneral() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(Self.funeral))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == StageRefusal(reasons: [
            TimeReason(
                id: "ev_funeral",
                says: try fixture.object(#"{"/time": \#(Self.yearTime(4))}"#),
                points: [
                    PointRange(
                        point: .event("ev_funeral", .start),
                        allows: TimeRange(earliest: nil, latest: fixture.date(3, 1, 1, 0))
                    ),
                    PointRange(point: .event("ev_funeral", .end), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "ev_learn",
                says: try fixture.object(#"""
                    {"/time": \#(Self.yearTime(3)), "/effects/0": \#(Self.learns(#""of": "ev_poison""#))}
                    """#),
                points: [
                    PointRange(point: .event("ev_learn", .start), allows: unbounded),
                    PointRange(
                        point: .event("ev_learn", .end),
                        allows: TimeRange(earliest: fixture.date(4, 1, 1, 0), latest: nil)
                    )
                ]
            ),
            TimeReason(
                id: "st",
                says: try fixture.object(#"{"/holds": {"not": \#(Self.knows(at: #""ev_funeral""#))}}"#),
                points: [
                    PointRange(
                        point: .event("ev_funeral", .start),
                        allows: TimeRange(earliest: fixture.date(4, 1, 1, 0), latest: fixture.date(4, 1, 1, 0))
                    )
                ]
            )
        ]))
    }
    
    @Test("not believing what was come to believe before is refused whole")
    func refusesOmen() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(Self.omen))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == StageRefusal(reasons: [
            TimeReason(
                id: "ev_late",
                says: try fixture.object(#"{"/time": \#(Self.yearTime(3))}"#),
                points: [
                    PointRange(
                        point: .event("ev_late", .start),
                        allows: TimeRange(earliest: nil, latest: fixture.date(2, 1, 1, 0))
                    ),
                    PointRange(point: .event("ev_late", .end), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "ev_omen",
                says: try fixture.object(#"{"/time": \#(Self.yearTime(2))}"#),
                points: [
                    PointRange(point: .event("ev_omen", .start), allows: unbounded),
                    PointRange(
                        point: .event("ev_omen", .end),
                        allows: TimeRange(earliest: fixture.date(3, 1, 1, 0), latest: nil)
                    )
                ]
            ),
            TimeReason(
                id: "st",
                says: try fixture.object(#"{"/holds": {"not": \#(Self.believes(at: "ev_late"))}}"#),
                points: [
                    PointRange(
                        point: .event("ev_late", .start),
                        allows: TimeRange(earliest: fixture.date(3, 1, 1, 0), latest: fixture.date(3, 1, 1, 0))
                    )
                ]
            )
        ]))
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func event(_ id: String, _ fields: String) -> String {
        TimeFixture.event(id, fields)
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        TimeFixture.statement(id, proposition)
    }
    
    /// An event in `year` whose one effect is a `learns` of Kael with `fields`.
    private static func learning(_ id: String, year: Int, _ fields: String) -> String {
        event(id, #"\#(TimeFixture.year(year)), "effects": [\#(learns(fields))]"#)
    }
    
    /// A `learns` effect of Kael with `fields` such as `of`, `that`, `from` or `ends`.
    private static func learns(_ fields: String) -> String {
        #"{"kind": "learns", "entity": "kael", \#(fields)}"#
    }
    
    /// That Kael knows of the poisoning at `moment`, through the stage `stage` names where given.
    private static func knows(stage: String? = nil, at moment: String) -> String {
        let named = stage.map { #""stage": "\#($0)", "# } ?? ""
        
        return #"{"knows": {"entity": "kael", \#(named)"event": "ev_poison", "at": \#(moment)}}"#
    }
    
    /// An event in `year` whose one effect is a `believes` of Kael that x, or, with `ends`, its stop.
    private static func believing(_ id: String, year: Int, ends: Bool) -> String {
        let stop = ends ? #", "ends": true"# : ""
        
        return event(id, #"""
            \#(TimeFixture.year(year)),
            "effects": [{"kind": "believes", "entity": "kael", "claim": {"text": "x"}\#(stop)}]
            """#)
    }
    
    /// That Kael believes x at the event `anchor` names.
    private static func believes(at anchor: String) -> String {
        #"{"believes": {"entity": "kael", "that": {"text": "x"}, "at": "\#(anchor)"}}"#
    }
    
    private static func yearTime(_ year: Int) -> String {
        #"{"at": {"year": \#(year), "month": 1, "day": 1, "hour": 0}}"#
    }
}
