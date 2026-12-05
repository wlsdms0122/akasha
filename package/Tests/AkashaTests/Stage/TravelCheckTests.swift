//
//  TravelCheckTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The `travel` check over the histories the time stage leaves.
@Suite("Travel Check Tests")
struct TravelCheckTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    /// The inn and the smithy lie in the town; the keep lies in no place.
    private static let world = [TimeFixture.calendar, mara] + [
        place("town", within: nil),
        place("inn", within: "town"),
        place("smithy", within: "town"),
        place("keep", within: nil)
    ]
    private static let branches = [#"{"type": "branch", "id": "br_a"}"#, #"{"type": "branch", "id": "br_b"}"#]
    
    /// Worlds with a pair that fails in every history, and the reasons the check gives.
    private static let refusals: [([String], [CheckReason])] = [
        // Siblings with no route, whose stays overlap in every history.
        (
            world + [
                event("ev_a", #"\#(hour(1, 12)), "duration": {"hour": 3}, "place": "inn", \#(present)"#),
                event("ev_b", #"\#(hour(1, 13)), "duration": {"hour": 1}, "place": "smithy", \#(present)"#)
            ],
            [reason(["ev_a", "ev_b"], gap: 0, isStrict: false, needed: 0, route: nil)]
        ),
        // A move to the smithy at the end of an event at the inn, without `way`: both hold its end.
        (
            world + [
                event("ev_a", #"\#(hour(1, 12)), "place": "inn", \#(present), "effects": [\#(moves("smithy"))]"#)
            ],
            [reason(["ev_a", "ev_a"], gap: 0, isStrict: false, needed: 0, route: nil)]
        ),
        // The route takes three days, and at most two lie between the stays.
        (
            world + [
                route("rt", "", days: 3),
                event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
                event("ev_b", #"\#(TimeFixture.day(2)), "place": "keep", \#(present)"#)
            ],
            [reason(["ev_a", "ev_b"], gap: 48, isStrict: true, needed: 72, route: "rt")]
        ),
        // By carriage the trip takes five days, the greater of the general route's one and the carriage's five.
        (
            world + [
                route("rt", "", days: 1),
                route("rt_carriage", #""means": "carriage""#, days: 5),
                event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
                event("ev_arrive", #"\#(TimeFixture.day(4)), "effects": [\#(moves("keep", by: "carriage"))]"#)
            ],
            [reason(["ev_a", "ev_arrive"], gap: 96, isStrict: true, needed: 120, route: "rt_carriage")]
        ),
        // A move without `way` explains nothing, so each stay at the keep is held to the route.
        (
            world + [
                route("rt", "", days: 3),
                event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
                event("ev_move", #"\#(TimeFixture.day(2)), "effects": [\#(moves("keep"))]"#),
                event("ev_b", #"\#(TimeFixture.day(3)), "place": "keep", \#(present)"#)
            ],
            [
                reason(["ev_a", "ev_b"], gap: 72, isStrict: true, needed: 72, route: "rt"),
                reason(["ev_a", "ev_move"], gap: 48, isStrict: true, needed: 72, route: "rt")
            ]
        ),
        // The stay at the keep holds in `br_b` alone, so the pair fails there only.
        (
            world + branches + [
                route("rt", "", days: 3),
                event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
                event("ev_b", #"\#(TimeFixture.day(2)), "place": "keep", \#(present), "branches": ["br_b"]"#)
            ],
            [reason(["ev_a", "ev_b"], gap: 48, isStrict: true, needed: 72, route: "rt", branch: "br_b")]
        ),
        // The route holds in `br_b` alone, so the trip has a travel time there only.
        (
            world + branches + [
                route("rt", #""branches": ["br_b"]"#, days: 3),
                event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
                event("ev_b", #"\#(TimeFixture.day(2)), "place": "keep", \#(present)"#)
            ],
            [reason(["ev_a", "ev_b"], gap: 48, isStrict: true, needed: 72, route: "rt", branch: "br_b")]
        )
    ]
    
    /// Worlds with no pair that fails in every history.
    private static let acceptances: [[String]] = [
        // Four days may lie between the stays, more than the route's three.
        world + [
            route("rt", "", days: 3),
            event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
            event("ev_b", #"\#(TimeFixture.day(4)), "place": "keep", \#(present)"#)
        ],
        // The town contains the inn.
        world + [
            event("ev_a", #"\#(hour(1, 12)), "duration": {"hour": 3}, "place": "inn", \#(present)"#),
            event("ev_b", #"\#(hour(1, 13)), "duration": {"hour": 1}, "place": "town", \#(present)"#)
        ],
        // The move to the smithy says how she got there.
        world + [
            event("ev_a", #"""
                \#(hour(1, 12)), "place": "inn", \#(present), "effects": [\#(moves("smithy", way: "the back door"))]
                """#)
        ],
        // An explained move to the keep lies between the inn and the keep in every history.
        world + [
            route("rt", "", days: 3),
            event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present)"#),
            event("ev_move", #"\#(TimeFixture.day(2)), "effects": [\#(moves("keep", way: "a gate of light"))]"#),
            event("ev_b", #"\#(TimeFixture.day(3)), "place": "keep", \#(present)"#)
        ],
        // Mara comes back on day 5 from her death on day 20: her two stages are at the inn and the keep at once.
        [TimeFixture.calendar, mara] + [place("inn", within: nil), place("keep", within: nil)] + [
            event("ev_birth", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
            event("ev_death", #"""
                \#(TimeFixture.day(20)), "effects": [{"kind": "exists", "entity": "mara", "ends": true}]
                """#),
            event("ev_return", #"""
                \#(TimeFixture.day(5)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_death"}]
                """#),
            event("ev_young", #"\#(hour(5, 12)), "participants": [\#(entry("ev_birth", at: "inn"))]"#),
            event("ev_old", #"\#(hour(5, 12)), "participants": [\#(entry("ev_return", at: "keep"))]"#)
        ],
        // Mara splits on day 5 into two stages, one at the inn and one at the keep at the same hour.
        [TimeFixture.calendar, mara] + [place("inn", within: nil), place("keep", within: nil)] + [
            event("ev_birth", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
            event("ev_part", #"""
                \#(hour(5, 11)), "effects": [{"kind": "exists", "entity": "mara", "ends": true}]
                """#),
            event("ev_north", #"""
                \#(hour(5, 11)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_part"}]
                """#),
            event("ev_south", #"""
                \#(hour(5, 11)), "effects": [{"kind": "exists", "entity": "mara", "from": ["ev_part"]}]
                """#),
            event("ev_inn", #"\#(hour(5, 12)), "participants": [\#(entry("ev_north", at: "inn"))]"#),
            event("ev_keep", #"\#(hour(5, 12)), "participants": [\#(entry("ev_south", at: "keep"))]"#)
        ],
        // The two stays hold in different branches only.
        world + branches + [
            route("rt", "", days: 3),
            event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", \#(present), "branches": ["br_a"]"#),
            event("ev_b", #"\#(TimeFixture.day(2)), "place": "keep", \#(present), "branches": ["br_b"]"#)
        ]
    ]
    
    private static let present = #""participants": [{"entity": "mara"}]"#
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a pair of stays that fails travel in every history gives a reason with its five fields", arguments: refusals)
    func reportsFailingPairs(records: [String], reasons: [CheckReason]) throws {
        // Given
        let sut = TravelCheck(history: try TimeStage(canon: try fixture.canon(records)).history())
        
        // When
        let found = StageRefusal(reasons: sut.reasons())
        
        // Then
        #expect(found == StageRefusal(reasons: reasons))
    }
    
    @Test("a world in which every pair of stays may be fine gives no reason", arguments: acceptances)
    func acceptsPairs(records: [String]) throws {
        // Given
        let sut = TravelCheck(history: try TimeStage(canon: try fixture.canon(records)).history())
        
        // When
        let found = sut.reasons()
        
        // Then
        #expect(found.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func event(_ id: String, _ fields: String) -> String {
        TimeFixture.event(id, fields)
    }
    
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// A route between the inn and the keep of `days` days, with `fields` such as `means`.
    private static func route(_ id: String, _ fields: String, days: Int) -> String {
        let extra = fields.isEmpty ? "" : ", \(fields)"
        
        return #"{"type": "route", "id": "\#(id)", "a": "inn", "b": "keep", "travel": {"day": \#(days)}\#(extra)}"#
    }
    
    private static func moves(_ place: String, by means: String? = nil, way: String? = nil) -> String {
        let by = means.map { #", "means": "\#($0)""# } ?? ""
        let explained = way.map { #", "way": "\#($0)""# } ?? ""
        
        return #"{"kind": "location", "entity": "mara", "place": "\#(place)"\#(by)\#(explained)}"#
    }
    
    /// A participant entry of Mara's stage begun by `stage`, at `place`.
    private static func entry(_ stage: String, at place: String) -> String {
        #"{"entity": "mara", "stage": "\#(stage)", "place": "\#(place)"}"#
    }
    
    /// The `time` field placing an event in an hour of a day of month 1 of year 1.
    private static func hour(_ day: Int, _ hour: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day), "hour": \#(hour)}}"#
    }
    
    private static func reason(
        _ stays: [String],
        gap: Int,
        isStrict: Bool,
        needed: Int,
        route: String?,
        branch: String? = nil
    ) -> CheckReason {
        let bound = [
            JSONMember(name: "value", value: JSONValue(gap)),
            JSONMember(name: "strict", value: .bool(isStrict))
        ]
        
        return CheckReason(check: "travel", branch: branch, fields: [
            JSONMember(name: "entity", value: .string("mara")),
            JSONMember(name: "stays", value: .array(stays.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: bound))),
            JSONMember(name: "needed", value: JSONValue(needed)),
            JSONMember(name: "route", value: JSONValue(route))
        ])
    }
}
