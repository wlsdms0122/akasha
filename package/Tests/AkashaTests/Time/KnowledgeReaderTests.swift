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
    private static let poison = event("ev_poison", TimeFixture.year(2))
    private static let crowned = #"{"did": {"entity": "kael", "event": "ev_crown"}}"#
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
    
    /// Worlds whose believing has a history.
    private static let soundWorlds: [[String]] = [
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
                "effects": [{"kind": "believes", "entity": "kael", "that": \#(crowned)}]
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
                "effects": [{"kind": "believes", "entity": "kael", "that": \#(crowned)}]
                """#),
            statement("st", #"{"believes": {"entity": "kael", "that": \#(crowned), "at": "ev_early"}}"#)
        ],
        // In year 6 the later stage has lived 31 years, past the 19 of the first stage's coming to believe.
        traveller + [
            event("ev_omen", #"""
                \#(TimeFixture.year(20)),
                "effects": [{"kind": "believes", "entity": "kael", "stage": "ev_birth", "that": {"text": "x"}}]
                """#),
            statement("st", #"""
                {"believes": {"entity": "kael", "stage": "ev_arrive", "that": {"text": "x"}, "at": "ev_late"}}
                """#)
        ]
    ]
    
    /// Worlds whose believing leaves no history, and the ids of their minimal conflicting set.
    private static let conflicts: [([String], [String])] = [
        (
            people + [
                believing("ev_omen", year: 2, ends: false),
                believing("ev_doubt", year: 3, ends: true),
                event("ev_late", TimeFixture.year(4)),
                statement("st", believes(at: "ev_late"))
            ],
            ["ev_doubt", "ev_late", "ev_omen", "st"]
        ),
        (omen, ["ev_late", "ev_omen", "st"])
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
    @Test("a world whose believing holds in a history is accepted", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a world whose believing leaves no history is refused with a minimal set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("knowing nothing at the funeral of what was learned before it is refused whole")
    func refusesFuneral() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.funeral))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "ev_funeral",
                constraints: try fixture.object(#"{"/time": \#(Self.yearTime(4))}"#),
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
                constraints: try fixture.object(#"""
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
                constraints: try fixture.object(#"{"/holds": {"not": \#(Self.knows(at: #""ev_funeral""#))}}"#),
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
        let sut = TimePhase(canon: try fixture.canon(Self.omen))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "ev_late",
                constraints: try fixture.object(#"{"/time": \#(Self.yearTime(3))}"#),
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
                constraints: try fixture.object(#"{"/time": \#(Self.yearTime(2))}"#),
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
                constraints: try fixture.object(#"{"/holds": {"not": \#(Self.believes(at: "ev_late"))}}"#),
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
    
    /// That Kael knows of the poisoning at `moment`.
    private static func knows(at moment: String) -> String {
        #"{"knows": {"entity": "kael", "event": "ev_poison", "at": \#(moment)}}"#
    }
    
    /// An event in `year` whose one effect is a `believes` of Kael that x, or, with `ends`, its stop.
    private static func believing(_ id: String, year: Int, ends: Bool) -> String {
        let stop = ends ? #", "ends": true"# : ""
        
        return event(id, #"""
            \#(TimeFixture.year(year)),
            "effects": [{"kind": "believes", "entity": "kael", "that": {"text": "x"}\#(stop)}]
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
