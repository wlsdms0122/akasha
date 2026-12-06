//
//  StageMapTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Stages read in each branch, solved by the time phase that reads them.
@Suite("Stage Map Tests")
struct StageMapTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let branchA = #"{"type": "branch", "id": "br_a"}"#
    private static let branchB = #"{"type": "branch", "id": "br_b"}"#
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    private static let ends = #"{"kind": "exists", "entity": "mara", "ends": true}"#
    private static let present = #""participants": [{"entity": "mara"}]"#
    private static let kael = #"{"type": "entity", "id": "kael", "kind": "person"}"#
    private static let inn = #"{"type": "entity", "id": "inn", "kind": "place"}"#
    /// Kael, who stays in `br_b`, knows Mara's departure from `br_a` in year 40.
    private static let kaelKnowsDeparture = #"{"knows": {"entity": "kael", "event": "ev_depart", "at": "ev_x"}}"#
    /// Mara, as read in her arriving stage in year 7, does not know the funeral she went to in `br_a` in year 20.
    private static let arrivalForgetsFuneral = #"""
        {"not": {"knows": {"entity": "mara", "stage": "ev_arrive", "event": "ev_funeral", "at": "ev_q"}}}
        """#
    /// Mara is born in year 1, and her first stage stops at a fire in year 10 in `br_a`.
    private static let mother = [
        TimeFixture.calendar,
        mara,
        branchA,
        branchB,
        event("ev_birth", hour(1), effects: born),
        event("ev_fire", hour(10), branches: #"["br_a"]"#, effects: ends)
    ]
    /// Mara is born in year 1 and leaves `br_a` in year 31, arriving in `br_b` in year 5, as old as she left.
    private static let traveller = [
        TimeFixture.calendar,
        mara,
        branchA,
        branchB,
        event(
            "ev_arrive",
            hour(5),
            branches: #"["br_b"]"#,
            effects: #"{"kind": "exists", "entity": "mara", "from": "ev_depart"}"#
        ),
        event("ev_birth", hour(1), effects: born),
        event("ev_depart", hour(31), branches: #"["br_a"]"#, effects: ends)
    ]
    /// Mara is born only in `br_a`, leaves it in year 20 and arrives in `br_b` in year 30.
    private static let newcomer = [
        TimeFixture.calendar,
        mara,
        branchA,
        branchB,
        event(
            "ev_arrive",
            hour(30),
            branches: #"["br_b"]"#,
            effects: #"{"kind": "exists", "entity": "mara", "from": "ev_depart"}"#
        ),
        event("ev_birth", hour(1), branches: #"["br_a"]"#, effects: born),
        event("ev_depart", hour(20), branches: #"["br_a"]"#, effects: ends)
    ]
    
    /// Worlds that have a history.
    private static let soundWorlds: [[String]] = [
        // Her first stage runs on in `br_b`, where she takes part in an event after the fire.
        mother + [event("ev_after", hour(20), branches: #"["br_b"]"#, fields: present)],
        mother + [statement("st", branches: #"["br_b"]"#, exists(at: "ev_late"))] + [event("ev_late", hour(20))],
        // In `br_b` her first stage runs on past her departure, and she meets her younger self.
        traveller + [
            event("ev_late", hour(40), branches: #"["br_b"]"#, fields: present),
            event("ev_meet", hour(6), branches: #"["br_b"]"#, fields: #"""
                "participants": [{"entity": "mara", "stage": "ev_birth"}, {"entity": "mara", "stage": "ev_arrive"}]
                """#)
        ],
        // In year 12 her first stage holds the event in both branches.
        crossed(meeting: 12),
        // She is in `br_b` only from her arrival.
        newcomer + [event("ev_late", hour(40), branches: #"["br_b"]"#, fields: present)],
        // Each branch fixes its own value of a `text` and its own position.
        traveller + [
            inn,
            event("ev_q", hour(7)),
            statement("st_a", branches: #"["br_a"]"#, #"{"text": "rain"}"#),
            statement("st_b", branches: #"["br_b"]"#, #"{"not": {"text": "rain"}}"#),
            statement("st_c", branches: #"["br_a"]"#, located(at: "ev_q")),
            statement("st_d", branches: #"["br_b"]"#, #"{"not": \#(located(at: "ev_q"))}"#)
        ]
    ]
    
    /// Worlds that have no history, with their minimal conflicting sets.
    private static let conflicts: [([String], [String])] = [
        // A reference without `stage` means one stage in both branches, and each branch holds the event in another.
        (crossed(meeting: 20), ["ev_die", "ev_meet", "ev_vanish"]),
        (mother + [event("ev_after", hour(20), branches: #"["br_a"]"#, fields: present)], ["ev_after", "ev_fire"]),
        (newcomer + [event("ev_early", hour(10), branches: #"["br_b"]"#, fields: present)], ["ev_arrive", "ev_early"]),
        (
            mother + [event("ev_b", hour(2), branches: #"["br_b"]"#)]
                + [statement("st", branches: #"["br_a"]"#, #"{"did": {"event": "ev_b"}}"#)],
            ["st"]
        ),
        (
            mother + [statement("st", branches: #"["br_a"]"#, exists(at: "ev_late"))] + [event("ev_late", hour(20))],
            ["ev_fire", "ev_late", "st"]
        ),
        (
            traveller + [kael, event("ev_x", hour(40)), statement("st", branches: #"["br_b"]"#, kaelKnowsDeparture)],
            ["st"]
        ),
        (
            traveller + [
                event("ev_funeral", hour(20), branches: #"["br_a"]"#, fields: present),
                event("ev_q", hour(7)),
                statement("st", branches: #"["br_b"]"#, arrivalForgetsFuneral)
            ],
            ["ev_arrive", "ev_depart", "ev_funeral", "ev_q", "st"]
        ),
        // The two statements of `br_a` conflict; that of `br_b` reads another choice.
        (
            traveller + [
                statement("st_a", branches: #"["br_a"]"#, #"{"text": "rain"}"#),
                statement("st_b", branches: #"["br_b"]"#, #"{"text": "rain"}"#),
                statement("st_c", branches: #"["br_a"]"#, #"{"not": {"text": "rain"}}"#)
            ],
            ["st_a", "st_c"]
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose readings hold every presence, stop and statement in each branch has a history",
          arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_birth", .start)) != nil)
    }
    
    @Test("a world whose readings leave no history is refused with a minimal conflicting set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("an event after the stop of its only stage in its branch is refused with the branches of each record")
    func refusesEventAfterStopInBranch() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(
            Self.mother + [Self.event("ev_after", Self.hour(20), branches: #"["br_a"]"#, fields: Self.present)]
        ))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "ev_after",
                branches: ["br_a"],
                constraints: try fixture.object(
                    #"{"/time": \#(Self.hour(20)), "/participants/0": {"entity": "mara"}}"#
                ),
                points: [
                    PointRange(point: .event("ev_after", .start), allows: unbounded),
                    PointRange(point: .event("ev_after", .end), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "ev_fire",
                branches: ["br_a"],
                constraints: try fixture.object(#"{"/time": \#(Self.hour(10)), "/effects/0": \#(Self.ends)}"#),
                points: [
                    PointRange(point: .event("ev_fire", .start), allows: unbounded),
                    PointRange(point: .event("ev_fire", .end), allows: unbounded)
                ]
            )
        ]))
    }
    
    @Test("a friend who stayed is refused knowing a departure of the branch the traveller left")
    func refusesKnowingAcrossBranches() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.traveller + [
            Self.kael,
            Self.event("ev_x", Self.hour(40)),
            Self.statement("st", branches: #"["br_b"]"#, Self.kaelKnowsDeparture)
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal == PhaseRefusal(reasons: [
            TimeReason(
                id: "st",
                branches: ["br_b"],
                constraints: try fixture.object(#"{"/holds": \#(Self.kaelKnowsDeparture)}"#),
                points: [
                    PointRange(
                        point: .event("ev_x", .start),
                        allows: TimeRange(earliest: nil, latest: nil)
                    )
                ]
            )
        ]))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Mara is born in year 1 and begins a later stage in year 5 from her death in `br_b` in year 15; in `br_a` that
    /// later stage vanishes in year 15. She meets someone in both branches.
    private static func crossed(meeting year: Int) -> [String] {
        [
            TimeFixture.calendar,
            mara,
            branchA,
            branchB,
            event(
                "ev_arrive",
                hour(5),
                effects: #"{"kind": "exists", "entity": "mara", "from": "ev_die"}"#
            ),
            event("ev_birth", hour(1), effects: born),
            event(
                "ev_die",
                hour(15),
                branches: #"["br_b"]"#,
                effects: #"{"kind": "exists", "entity": "mara", "ends": true, "stage": "ev_birth"}"#
            ),
            event("ev_meet", hour(year), branches: #"["br_a", "br_b"]"#, fields: present),
            event(
                "ev_vanish",
                hour(15),
                branches: #"["br_a"]"#,
                effects: #"{"kind": "exists", "entity": "mara", "ends": true, "stage": "ev_arrive"}"#
            )
        ]
    }
    
    private static func event(
        _ id: String,
        _ time: String,
        branches: String? = nil,
        effects: String? = nil,
        fields: String? = nil
    ) -> String {
        var members = [#""time": \#(time)"#]
        if let branches {
            members.append(#""branches": \#(branches)"#)
        }
        if let effects {
            members.append(#""effects": [\#(effects)]"#)
        }
        if let fields {
            members.append(fields)
        }
        
        return TimeFixture.event(id, members.joined(separator: ", "))
    }
    
    private static func statement(_ id: String, branches: String, _ proposition: String) -> String {
        #"{"type": "statement", "id": "\#(id)", "branches": \#(branches), "holds": \#(proposition)}"#
    }
    
    private static func located(at event: String) -> String {
        #"{"located": {"entity": "mara", "place": "inn", "at": "\#(event)"}}"#
    }
    
    private static func exists(at event: String) -> String {
        #"{"exists": {"entity": "mara", "at": "\#(event)"}}"#
    }
    
    /// Hour 0 of day 1 of a year.
    private static func hour(_ year: Int) -> String {
        #"{"at": {"year": \#(year), "month": 1, "day": 1, "hour": 0}}"#
    }
}
