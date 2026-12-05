//
//  WhereaboutsReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The constraints places and `located` make, solved by the time stage that reads them.
@Suite("Whereabouts Reader Tests")
struct WhereaboutsReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    /// The inn lies in the town; the keep lies in no place.
    private static let places = [
        place("town", within: nil),
        place("inn", within: "town"),
        place("keep", within: nil)
    ]
    /// A house built in year 1 and burned in year 3, and a room in it.
    private static let house = [
        place("house", within: nil),
        place("room", within: "house"),
        event("ev_build", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "house"}]"#),
        event("ev_fire", #"\#(TimeFixture.year(3)), "effects": [{"kind": "exists", "entity": "house", "ends": true}]"#)
    ]
    /// A hall founded in year 5.
    private static let hall = [
        place("hall", within: nil),
        event("ev_found", #"\#(TimeFixture.year(5)), "effects": [{"kind": "exists", "entity": "hall"}]"#)
    ]
    /// Mara is at the inn at hour 12 of day 1.
    private static let atInn = [TimeFixture.calendar, mara] + places + [
        event("ev_p", #"\#(hour(1, 12)), "place": "inn", "participants": [{"entity": "mara"}]"#)
    ]
    
    /// Worlds that have a history.
    private static let soundWorlds: [[String]] = [
        [TimeFixture.calendar, mara] + hall + [
            event("ev_meet", #"\#(TimeFixture.year(6)), "place": "hall", "participants": [{"entity": "mara"}]"#)
        ],
        [TimeFixture.calendar, mara] + house + [
            event("ev_stay", #"\#(TimeFixture.year(2)), "participants": [{"entity": "mara", "place": "room"}]"#)
        ],
        [TimeFixture.calendar, mara] + places + [event("ev_meet", #"\#(TimeFixture.year(1)), "place": "town""#)],
        atInn + [statement("st", located("inn", at: #""ev_p""#))],
        atInn + [statement("st", located("town", at: #""ev_p""#))],
        atInn + [statement("st", #"{"not": \#(located("keep", at: #""ev_p""#))}"#)],
        atInn + [
            route("rt", ""),
            event("ev_q", TimeFixture.day(10)),
            statement("st", located("keep", at: #""ev_q""#))
        ],
        // The route's period lies in year 5, so a trip on day 1 may not take it, and there is no travel time.
        atInn + [
            route("rt", #""period": {"at": {"year": 5}}"#),
            event("ev_q", TimeFixture.day(2)),
            statement("st", located("keep", at: #""ev_q""#))
        ],
        [TimeFixture.calendar, mara] + places + [
            event("ev_move", #"\#(TimeFixture.day(5)), "effects": [\#(moves("keep", means: nil))]"#),
            statement("st", located("keep", at: #"{"event": "ev_move", "point": "end"}"#))
        ],
        // A general route of a day: with no means, the hours from day 8 to day 10 are long enough.
        [TimeFixture.calendar, mara] + places + [
            route("rt", "", days: 1),
            event("ev_arrive", #"\#(TimeFixture.day(10)), "effects": [\#(moves("keep", means: "carriage"))]"#),
            event("ev_q", TimeFixture.day(8)),
            statement("st", located("inn", at: #""ev_q""#))
        ]
    ]
    
    /// Worlds and a point each places exactly, as dates of `cal`: year, month, day, hour.
    private static let placements: [([String], TimePoint, [Int], [Int])] = [
        (
            atInn + [
                route("rt", ""),
                event("ev_q", #""time": [{"after": "ev_p"}, {"at": {"year": 1, "month": 1}}]"#),
                statement("st", located("keep", at: #""ev_q""#))
            ],
            .event("ev_q", .start),
            [1, 1, 4, 12],
            [1, 1, 31, 23]
        ),
        (
            [TimeFixture.calendar, mara] + house + [
                event("ev_stay", #""participants": [{"entity": "mara", "place": "room"}]"#)
            ],
            .event("ev_stay", .start),
            [1, 1, 1, 0],
            [3, 1, 1, 0]
        )
    ]
    
    /// Worlds that leave no history, and the ids of their minimal conflicting set.
    private static let conflicts: [([String], [String])] = [
        (
            [TimeFixture.calendar, mara] + hall + [
                event("ev_meet", #"\#(TimeFixture.year(3)), "place": "hall", "participants": [{"entity": "mara"}]"#)
            ],
            ["ev_found", "ev_meet"]
        ),
        (
            [TimeFixture.calendar, mara] + hall + [
                event("ev_move", #"\#(TimeFixture.year(3)), "effects": [\#(moves("hall", means: nil))]"#)
            ],
            ["ev_found", "ev_move"]
        ),
        (
            [TimeFixture.calendar, mara] + house + [
                event("ev_stay", #"\#(TimeFixture.year(5)), "participants": [{"entity": "mara", "place": "room"}]"#)
            ],
            ["ev_fire", "ev_stay"]
        ),
        (
            atInn + [
                route("rt", ""),
                event("ev_q", TimeFixture.day(2)),
                statement("st", located("keep", at: #""ev_q""#))
            ],
            ["ev_p", "ev_q", "st"]
        ),
        (
            atInn + [
                route("rt", #""period": {"at": {"year": 1}}"#),
                event("ev_q", TimeFixture.day(2)),
                statement("st", located("keep", at: #""ev_q""#))
            ],
            ["ev_p", "ev_q", "st"]
        ),
        (
            atInn + [
                route("rt", #""period": {"after": "ev_gate"}"#),
                event("ev_gate", TimeFixture.day(1)),
                event("ev_q", TimeFixture.day(2)),
                statement("st", located("keep", at: #""ev_q""#))
            ],
            ["ev_gate", "ev_p", "ev_q", "st"]
        ),
        // By carriage the trip takes five days, which is the greater.
        (
            [TimeFixture.calendar, mara] + places + [
                route("rt", "", days: 1),
                route("rt_carriage", #""means": "carriage""#, days: 5),
                event("ev_arrive", #"\#(TimeFixture.day(10)), "effects": [\#(moves("keep", means: "carriage"))]"#),
                event("ev_q", TimeFixture.day(8)),
                statement("st", located("inn", at: #""ev_q""#))
            ],
            ["ev_arrive", "ev_q", "st"]
        ),
        (
            [TimeFixture.calendar, mara] + places + [
                event("ev_p", #""place": "inn", "participants": [{"entity": "mara"}]"#),
                statement("st", #"{"not": \#(located("town", at: #""ev_p""#))}"#)
            ],
            ["ev_p", "st"]
        ),
        (
            [TimeFixture.calendar, mara] + places + [
                event("ev_q", ""),
                statement("st_a", located("inn", at: #""ev_q""#)),
                statement("st_b", #"{"not": \#(located("inn", at: #""ev_q""#))}"#)
            ],
            ["st_a", "st_b"]
        ),
        (
            [TimeFixture.calendar, mara] + places + [
                event("ev_q", ""),
                statement("st_a", located("inn", at: #""ev_q""#)),
                statement("st_b", located("keep", at: #""ev_q""#))
            ],
            ["st_a", "st_b"]
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose places and whereabouts hold in a history is accepted", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a point lies where a place or a located statement places it", arguments: placements)
    func placesPoints(records: [String], point: TimePoint, earliest: [Int], latest: [Int]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let range = try sut.history().timeRange(of: point)
        
        // Then
        #expect(range.earliest == fixture.date(earliest[0], earliest[1], earliest[2], earliest[3]))
        #expect(range.latest == fixture.date(latest[0], latest[1], latest[2], latest[3]))
    }
    
    @Test("a world whose places or whereabouts leave no history is refused with a minimal set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("a meeting at a hall before it was founded is refused whole")
    func refusesMeetingBeforeFounding() throws {
        // Given
        let found = #"{"kind": "exists", "entity": "hall"}"#
        let sut = TimeStage(canon: try fixture.canon([TimeFixture.calendar, Self.mara] + Self.hall + [
            Self.event("ev_meet", #"\#(TimeFixture.year(3)), "place": "hall", "participants": [{"entity": "mara"}]"#)
        ]))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        let unbounded = TimeRange(earliest: nil, latest: nil)
        #expect(refusal == StageRefusal(reasons: [
            TimeReason(
                id: "ev_found",
                says: try fixture.object(#"{"/time": \#(Self.yearTime(5)), "/effects/0": \#(found)}"#),
                points: [
                    PointRange(
                        point: .event("ev_found", .start),
                        allows: TimeRange(earliest: nil, latest: fixture.date(3, 1, 1, 0))
                    ),
                    PointRange(point: .event("ev_found", .end), allows: unbounded)
                ]
            ),
            TimeReason(
                id: "ev_meet",
                says: try fixture.object(#"""
                    {"/time": \#(Self.yearTime(3)), "/place": "hall", "/participants/0": {"entity": "mara"}}
                    """#),
                points: [
                    PointRange(point: .event("ev_meet", .start), allows: unbounded),
                    PointRange(point: .event("ev_meet", .end), allows: unbounded)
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
    
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// A route between the inn and the keep of `days` days, with `fields` such as `period` or `means`.
    private static func route(_ id: String, _ fields: String, days: Int = 3) -> String {
        let extra = fields.isEmpty ? "" : ", \(fields)"
        
        return #"{"type": "route", "id": "\#(id)", "a": "inn", "b": "keep", "travel": {"day": \#(days)}\#(extra)}"#
    }
    
    private static func located(_ place: String, at moment: String) -> String {
        #"{"located": {"entity": "mara", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    private static func moves(_ place: String, means: String?) -> String {
        let by = means.map { #", "means": "\#($0)""# } ?? ""
        
        return #"{"kind": "location", "entity": "mara", "place": "\#(place)"\#(by)}"#
    }
    
    /// The `time` field placing an event in an hour of a day of month 1 of year 1.
    private static func hour(_ day: Int, _ hour: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day), "hour": \#(hour)}}"#
    }
    
    private static func yearTime(_ year: Int) -> String {
        #"{"at": {"year": \#(year), "month": 1, "day": 1, "hour": 0}}"#
    }
}
