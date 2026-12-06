//
//  RecordTimeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The constraints statements of `text`, `did`, `says` and `fluent` make, solved by the time stage that reads them.
@Suite("Record Time Reader Tests")
struct RecordTimeReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let calmMara = #"""
        {"type": "entity", "id": "mara", "kind": "person", "attributes": {"mood": "calm"},
         "relations": [{"relation": "member", "b": "guild"}]}
        """#
    private static let guild = #"{"type": "entity", "id": "guild", "kind": "group"}"#
    private static let angry = #"{"kind": "attribute", "entity": "mara", "key": "mood", "value": "angry"}"#
    private static let calm = #"{"kind": "attribute", "entity": "mara", "key": "mood", "value": "calm"}"#
    private static let leaves = #"{"kind": "relation", "a": "mara", "relation": "member", "b": "guild", "ends": true}"#
    /// Mara is a member of the guild as a novice from her entry, before every point.
    private static let noviceMara = #"""
        {"type": "entity", "id": "mara", "kind": "person",
         "relations": [{"relation": "member", "b": "guild", "value": "novice"}]}
        """#
    /// Mara is born in year 1, leaves in year 31 and arrives, as old as she left, in year 5.
    private static let traveller = [
        TimeFixture.calendar,
        mara,
        TimeFixture.event("ev_arrive", #"\#(TimeFixture.year(5)), "effects": [\#(arrives)]"#),
        TimeFixture.event("ev_birth", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
        TimeFixture.event(
            "ev_depart",
            #"\#(TimeFixture.year(31)), "effects": [{"kind": "exists", "entity": "mara", "ends": true}]"#
        )
    ]
    private static let arrives = #"{"kind": "exists", "entity": "mara", "from": "ev_depart"}"#
    
    /// Worlds that have a history.
    private static let soundWorlds: [[String]] = [
        [mara, statement("st", #"{"text": "the sky is red", "truth": true}"#)],
        [mara, statement("st_a", #"{"text": "x"}"#), statement("st_b", #"{"text": "x"}"#)],
        [mara, statement("st_a", #"{"text": "x"}"#), statement("st_b", #"{"not": {"text": "y"}}"#)],
        // A text's value is fixed in each branch, so two branches may read it apart.
        [
            mara,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            statement("st_a", #"{"in": "br_a", "holds": {"text": "x"}}"#),
            statement("st_b", #"{"in": "br_b", "holds": {"not": {"text": "x"}}}"#)
        ],
        [mara, event("ev_a", #""participants": [{"entity": "mara"}]"#), statement("st", did("ev_a"))],
        [mara, event("ev_a", ""), statement("st", #"{"did": {"event": "ev_a"}}"#)],
        [mara, event("ev_a", ""), statement("st", #"{"not": \#(did("ev_a"))}"#)],
        [
            mara,
            event("ev_a", #""effects": [{"kind": "says", "entity": "mara", "claim": {"text": "x"}}]"#),
            statement("st", #"{"says": {"entity": "mara", "that": {"text": "x"}, "event": "ev_a"}}"#)
        ],
        traveller + [
            event("ev_meet", #"\#(TimeFixture.year(6)), "participants": [{"entity": "mara"}]"#),
            statement("st", #"{"did": {"entity": "mara", "stage": "ev_arrive", "event": "ev_meet"}}"#)
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(angry)]"#),
            event("ev_q", TimeFixture.day(3)),
            statement("st", mood("angry", at: "ev_q"))
        ],
        [TimeFixture.calendar, mara, event("ev_q", TimeFixture.day(3)), statement("st", mood("calm", at: "ev_q"))],
        [
            TimeFixture.calendar,
            calmMara,
            guild,
            event("ev_q", TimeFixture.day(3)),
            statement("st_a", #"{"not": \#(mood("angry", at: "ev_q"))}"#),
            statement("st_b", member(at: "ev_q"))
        ],
        [
            TimeFixture.calendar,
            calmMara,
            guild,
            event("ev_a", #"\#(TimeFixture.day(2)), "effects": [\#(leaves)]"#),
            event("ev_q", TimeFixture.day(3)),
            statement("st", #"{"not": \#(member(at: "ev_q"))}"#)
        ],
        [
            TimeFixture.calendar,
            calmMara,
            guild,
            event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
            statement("st", mood("angry", at: #"{"at": {"year": 1, "month": 1}}"#))
        ],
        [
            TimeFixture.calendar,
            mara,
            event("ev_p", ""),
            event("ev_q", ""),
            statement("st_a", mood("calm", at: "ev_p")),
            statement("st_b", #"{"not": \#(mood("angry", at: "ev_q"))}"#)
        ],
        // In her personal order, her anger in year 20 of her first stage comes before year 6 of her later one.
        traveller + [
            event("ev_q", TimeFixture.year(6)),
            event("ev_x", #"\#(TimeFixture.year(20)), "effects": [\#(angryIn("ev_birth"))]"#),
            statement("st", #"{"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_q"}"#)
        ],
        // Made an elder on day 5, she is a novice no more on day 7.
        [
            TimeFixture.calendar,
            mara,
            guild,
            event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(joins("novice"))]"#),
            event("ev_b", #"\#(TimeFixture.day(5)), "effects": [\#(joins("elder"))]"#),
            event("ev_q", TimeFixture.day(7)),
            statement("st_a", #"{"not": \#(member("novice", at: "ev_q"))}"#),
            statement("st_b", member("elder", at: "ev_q"))
        ],
        // An end of another value stops nothing she is.
        [
            TimeFixture.calendar,
            noviceMara,
            guild,
            event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(joins("elder", ends: true))]"#),
            event("ev_q", TimeFixture.day(3)),
            statement("st", member("novice", at: "ev_q"))
        ]
    ]
    
    /// Worlds and a point each places exactly, as dates of `cal`: year, month, day, hour.
    private static let placements: [([String], TimePoint, [Int], [Int])] = [
        (
            [
                TimeFixture.calendar,
                calmMara,
                guild,
                event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
                event("ev_b", #"\#(TimeFixture.day(5)), "effects": [\#(calm)]"#),
                event("ev_q", ""),
                statement("st", mood("angry", at: "ev_q"))
            ],
            .event("ev_q", .start),
            [1, 1, 3, 0],
            [1, 1, 5, 23]
        ),
        (
            [
                TimeFixture.calendar,
                calmMara,
                guild,
                event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
                event("ev_q", #""time": {"at": {"year": 1}}"#),
                statement("st", #"{"not": \#(mood("angry", at: "ev_q"))}"#)
            ],
            .event("ev_q", .start),
            [1, 1, 1, 0],
            [1, 1, 3, 23]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
                event("ev_q", #""time": {"at": {"year": 1}}"#),
                statement("st_a", mood("calm", at: "ev_p")),
                event("ev_p", TimeFixture.day(1)),
                statement("st_b", #"{"not": \#(mood("calm", at: "ev_q"))}"#)
            ],
            .event("ev_q", .start),
            [1, 1, 3, 0],
            [1, 3, 31, 23]
        )
    ]
    
    /// Worlds that leave no history, and the ids of their minimal conflicting set.
    private static let conflicts: [([String], [String])] = [
        ([mara, statement("st", #"{"text": "x", "truth": false}"#)], ["st"]),
        ([mara, statement("st_a", #"{"text": "x"}"#), statement("st_b", #"{"not": {"text": "x"}}"#)], ["st_a", "st_b"]),
        ([mara, event("ev_a", ""), statement("st", did("ev_a"))], ["st"]),
        (
            [mara, event("ev_a", #""participants": [{"entity": "mara", "role": "host"}]"#), statement("st", #"""
                {"did": {"entity": "mara", "event": "ev_a", "role": "guest"}}
                """#)],
            ["st"]
        ),
        ([mara, event("ev_a", ""), statement("st", #"{"not": {"did": {"event": "ev_a"}}}"#)], ["st"]),
        (
            [
                mara,
                event("ev_a", #""effects": [{"kind": "says", "entity": "mara", "claim": {"text": "y"}}]"#),
                statement("st", #"{"says": {"entity": "mara", "that": {"text": "x"}, "event": "ev_a"}}"#)
            ],
            ["st"]
        ),
        (
            traveller + [
                event("ev_meet", #"\#(TimeFixture.year(3)), "participants": [{"entity": "mara"}]"#),
                statement("st", #"{"did": {"entity": "mara", "stage": "ev_arrive", "event": "ev_meet"}}"#)
            ],
            ["ev_arrive", "ev_meet", "st"]
        ),
        (
            traveller + [
                event("ev_meet", #"\#(TimeFixture.year(3)), "participants": [{"entity": "mara"}]"#),
                statement("st", #"{"not": {"did": {"entity": "mara", "stage": "ev_birth", "event": "ev_meet"}}}"#)
            ],
            ["ev_arrive", "ev_meet", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_p", ""),
                event("ev_q", ""),
                statement("st_a", mood("calm", at: "ev_p")),
                statement("st_b", mood("angry", at: "ev_q"))
            ],
            ["st_a", "st_b"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                guild,
                event("ev_p", ""),
                statement("st_a", member(at: "ev_p")),
                statement("st_b", #"{"not": \#(member(at: "ev_p"))}"#)
            ],
            ["st_a", "st_b"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
                event("ev_q", TimeFixture.day(5)),
                statement("st", #"{"not": \#(mood("angry", at: "ev_q"))}"#)
            ],
            ["ev_a", "ev_q", "st"]
        ),
        (
            [
                TimeFixture.calendar,
                mara,
                guild,
                event(
                    "ev_a",
                    #"\#(TimeFixture.day(3)), "effects": [\#(joins("elder")), \#(joins("elder", ends: true))]"#
                ),
                event("ev_q", TimeFixture.day(5)),
                statement("st", member("elder", at: "ev_q"))
            ],
            ["ev_a", "ev_q", "st"]
        ),
        (
            [TimeFixture.calendar, calmMara, guild, event("ev_q", ""), statement("st", mood("angry", at: "ev_q"))],
            ["st"]
        ),
        (
            [
                TimeFixture.calendar,
                calmMara,
                guild,
                event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
                statement("st", mood("angry", at: #"{"at": {"year": 1, "month": 1, "day": 2}}"#))
            ],
            ["ev_a", "st"]
        ),
        (
            traveller + [
                event("ev_q", TimeFixture.year(6)),
                event("ev_x", #"\#(TimeFixture.year(20)), "effects": [\#(angryIn("ev_birth"))]"#),
                statement(
                    "st",
                    #"{"not": {"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_q"}}"#
                )
            ],
            ["ev_arrive", "ev_depart", "ev_q", "ev_x", "st"]
        ),
        // Each of the three events placed elsewhere could leave her a novice at ev_q.
        (
            [
                TimeFixture.calendar,
                mara,
                guild,
                event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(joins("novice"))]"#),
                event("ev_b", #"\#(TimeFixture.day(5)), "effects": [\#(joins("elder"))]"#),
                event("ev_q", TimeFixture.day(7)),
                statement("st", member("novice", at: "ev_q"))
            ],
            ["ev_a", "ev_b", "ev_q", "st"]
        ),
        // Her entry stops every other value before every point, so wherever ev_q lies she is no elder.
        (
            [
                TimeFixture.calendar,
                noviceMara,
                guild,
                event("ev_q", TimeFixture.day(3)),
                statement("st", member("elder", at: "ev_q"))
            ],
            ["st"]
        ),
        // Before the first change she has at most one value, and without one is a value too.
        (
            [
                TimeFixture.calendar,
                mara,
                guild,
                event("ev_p", ""),
                statement("st_a", member("novice", at: "ev_p")),
                statement("st_b", member(at: "ev_p"))
            ],
            ["st_a", "st_b"]
        ),
        // The start of an elder stops a member without a value.
        (
            [
                TimeFixture.calendar,
                calmMara,
                guild,
                event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(joins("elder"))]"#),
                event("ev_q", TimeFixture.day(3)),
                statement("st", member(at: "ev_q"))
            ],
            ["ev_a", "ev_q", "st"]
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose statements of text, events and fluents hold in a history is accepted", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a point lies where a fluent statement places it", arguments: placements)
    func placesPoints(records: [String], point: TimePoint, earliest: [Int], latest: [Int]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let range = try sut.history().timeRange(of: point)
        
        // Then
        #expect(range.earliest == fixture.date(earliest[0], earliest[1], earliest[2], earliest[3]))
        #expect(range.latest == fixture.date(latest[0], latest[1], latest[2], latest[3]))
    }
    
    @Test("a world whose statements leave no history is refused with a minimal conflicting set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("two statements that give a fluent two values before its first change are refused whole")
    func refusesTwoInitialValues() throws {
        // Given
        let calmAtP = Self.mood("calm", at: "ev_p")
        let angryAtQ = Self.mood("angry", at: "ev_q")
        let sut = TimeStage(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.mara,
            Self.event("ev_p", ""),
            Self.event("ev_q", ""),
            Self.statement("st_a", calmAtP),
            Self.statement("st_b", angryAtQ)
        ]))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == StageRefusal(reasons: [
            TimeReason(
                id: "st_a",
                says: try fixture.object(#"{"/holds": \#(calmAtP)}"#),
                points: [PointRange(point: .event("ev_p", .start), allows: unbounded)]
            ),
            TimeReason(
                id: "st_b",
                says: try fixture.object(#"{"/holds": \#(angryAtQ)}"#),
                points: [PointRange(point: .event("ev_q", .start), allows: unbounded)]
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
    
    private static func did(_ event: String) -> String {
        #"{"did": {"entity": "mara", "event": "\#(event)"}}"#
    }
    
    private static func moodFluent(_ value: String) -> String {
        #"{"attribute": {"entity": "mara", "key": "mood", "value": "\#(value)"}}"#
    }
    
    /// Mara's mood is `value` at `at`, an event's id or a time.
    private static func mood(_ value: String, at: String) -> String {
        let moment = at.hasPrefix("{") ? at : #""\#(at)""#
        
        return #"{"fluent": \#(moodFluent(value)), "at": \#(moment)}"#
    }
    
    private static func member(at event: String) -> String {
        #"{"fluent": {"relation": {"a": "mara", "relation": "member", "b": "guild"}}, "at": "\#(event)"}"#
    }
    
    /// Mara is a member of the guild as `value` at the event.
    private static func member(_ value: String, at event: String) -> String {
        let fluent = #"{"relation": {"a": "mara", "relation": "member", "b": "guild", "value": "\#(value)"}}"#
        
        return #"{"fluent": \#(fluent), "at": "\#(event)"}"#
    }
    
    /// A `relation` effect making Mara a member of the guild as `value`, or with `ends` stopping it.
    private static func joins(_ value: String, ends: Bool = false) -> String {
        let end = ends ? #", "ends": true"# : ""
        
        return #"{"kind": "relation", "a": "mara", "relation": "member", "b": "guild", "value": "\#(value)"\#(end)}"#
    }
    
    private static func angryIn(_ stage: String) -> String {
        #"{"kind": "attribute", "entity": "mara", "stage": "\#(stage)", "key": "mood", "value": "angry"}"#
    }
}
