//
//  LastingStayTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The lasting stays of places (AKASHA-11, Whereabouts in one history): where a place lies, the moves that take it
/// elsewhere, and the checks they meet.
@Suite("Lasting Stay Tests")
struct LastingStayTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    /// A world in which no place has a stay of its own: Mara visits the inn, moves to the keep and is read there.
    private static let still = [TimeFixture.calendar, mara] + [
        place("town", within: nil),
        place("inn", within: "town"),
        place("keep", within: nil),
        #"{"type": "route", "id": "rt", "a": "inn", "b": "keep", "travel": {"day": 3}}"#,
        TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "place": "inn", "participants": [{"entity": "mara"}]"#),
        TimeFixture.event(
            "ev_b",
            #"\#(TimeFixture.day(9)), "effects": [{"kind": "location", "entity": "mara", "place": "keep"}]"#
        ),
        TimeFixture.statement("st_a", #"{"located": {"entity": "mara", "place": "town", "at": "ev_a"}}"#),
        TimeFixture.statement("st_b", #"{"not": \#(located("mara", "inn", day: 5))}"#)
    ]
    
    /// The ship lies in harbor A, inside kingdom A, and holds a cabin; harbor B lies in kingdom B, and the strait
    /// between the harbors takes four days. The tree lies in the forest of kingdom A, twenty days from the plains of
    /// kingdom B, and Riverton in kingdom A. The isle lies in no place.
    private static let world = [TimeFixture.calendar] + [
        place("pl_world", within: nil),
        place("pl_kingdom_a", within: "pl_world"),
        place("pl_harbor_a", within: "pl_kingdom_a"),
        place("pl_ship", within: "pl_harbor_a"),
        place("pl_cabin", within: "pl_ship"),
        place("pl_forest", within: "pl_kingdom_a"),
        place("pl_tree", within: "pl_forest"),
        place("pl_riverton", within: "pl_kingdom_a"),
        place("pl_kingdom_b", within: "pl_world"),
        place("pl_harbor_b", within: "pl_kingdom_b"),
        place("pl_plains", within: "pl_kingdom_b"),
        place("pl_sea", within: "pl_world"),
        place("pl_isle", within: nil),
        #"{"type": "route", "id": "rt_strait", "a": "pl_harbor_a", "b": "pl_harbor_b", "travel": {"day": 4}}"#,
        #"{"type": "route", "id": "rt_trail", "a": "pl_forest", "b": "pl_plains", "travel": {"day": 20}}"#
    ]
    /// The ship sails to harbor B from day 10 to day 20.
    private static let voyage = world + [move("ev_voyage", "pl_ship", to: "pl_harbor_b", at: 10, days: 10)]
    /// Seven voyages within an hour each, four days apart, the odd ones to harbor B and the even ones back to harbor A.
    private static let voyages = world + (1...7).map { index in
        move("ev_voyage_\(index)", "pl_ship", to: index % 2 == 1 ? "pl_harbor_b" : "pl_harbor_a", at: 4 * index - 2)
    }
    /// The isle is moved into the sea on day 10.
    private static let drift = world + [move("ev_drift", "pl_isle", to: "pl_sea", at: 10)]
    
    /// Worlds, a `located` of a place asked of them, and its truth.
    private static let readings: [([String], String, Truth)] = [
        // The ship lies in harbor A, its `within`, until the voyage starts.
        (voyage, located("pl_ship", "pl_harbor_a", day: 5), .true),
        (voyage, located("pl_ship", "pl_kingdom_a", day: 5), .true),
        // In harbor A it lies in no place inside it.
        (voyage, located("pl_ship", "pl_cabin", day: 5), .false),
        // Two days after leaving harbor A, the strait's four days keep it from harbor B.
        (voyage, located("pl_ship", "pl_harbor_b", day: 12), .false),
        (voyage, located("pl_ship", "pl_harbor_b", day: 25), .true),
        (voyages, located("pl_ship", "pl_harbor_a", day: 25), .true),
        (voyages, located("pl_ship", "pl_harbor_b", day: 28), .true),
        (voyages, located("pl_ship", "pl_harbor_a", day: 28), .false),
        // A place with no `within` lies in no other place until it is moved.
        (drift, located("pl_isle", "pl_world", day: 5), .false),
        (drift, located("pl_isle", "pl_isle", day: 5), .true),
        (drift, located("pl_isle", "pl_world", day: 15), .true),
        (world, located("pl_isle", "pl_world", day: 5), .false),
        (world, located("pl_riverton", "pl_kingdom_a", day: 5), .true)
    ]
    /// Worlds in which a pair of a place's stays fails `travel` in every history, and the reasons the check gives.
    private static let refusals: [([String], [CheckReason])] = [
        // Less than three days between harbor A and harbor B, and the strait takes four.
        (
            world + [move("ev_voyage", "pl_ship", to: "pl_harbor_b", at: 10, days: 2)],
            [reason("pl_ship", ["ev_voyage", "pl_ship"], gap: 72, isStrict: true, needed: 96, route: "rt_strait")]
        ),
        // At sea while it lies in harbor A, with no route between them.
        (
            world + [aboard("ev_battle", at: "pl_sea")],
            [reason("pl_ship", ["ev_battle", "pl_ship"], gap: 0, isStrict: false, needed: 0, route: nil)]
        ),
        // Ceded at one instant, with no route between the kingdoms.
        (
            world + [move("ev_treaty", "pl_riverton", to: "pl_kingdom_b", at: 20, isInstant: true)],
            [reason("pl_riverton", ["ev_treaty", "pl_riverton"], gap: 0, isStrict: false, needed: 0, route: nil)]
        ),
        // Less than eleven days of walking against the trail's twenty.
        (
            world + [move("ev_walk", "pl_tree", to: "pl_plains", at: 1, days: 10)],
            [reason("pl_tree", ["ev_walk", "pl_tree"], gap: 264, isStrict: true, needed: 480, route: "rt_trail")]
        )
    ]
    /// Worlds in which every pair of a place's stays may be fine.
    private static let acceptances: [[String]] = [
        world + [move("ev_voyage", "pl_ship", to: "pl_harbor_b", at: 10, days: 2, way: "carried by the storm")],
        world + [move("ev_treaty", "pl_riverton", to: "pl_kingdom_b", at: 20, isInstant: true, way: "ceded by treaty")],
        world + [move("ev_treaty", "pl_riverton", to: "pl_kingdom_b", at: 20, days: 1)],
        world + [move("ev_walk", "pl_tree", to: "pl_plains", at: 1, days: 30)],
        voyage
    ]
    /// Worlds that put a place inside a place it contains, and the records refused.
    private static let cycles: [([String], [String])] = [
        (world + [move("ev_sink", "pl_ship", to: "pl_cabin", at: 5)], ["ev_sink"]),
        (
            world + [aboard("ev_dock", at: "pl_cabin")],
            ["ev_dock"]
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world in which no place has a stay of its own builds the constraints and nodes it built before")
    func keepsWorldsWithoutMovers() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(Self.still))
        
        // When
        let constraints = sut.constraints
        let nodes = sut.network().nodeCount
        
        // Then
        #expect(constraints.count == 10)
        #expect(nodes == 13)
        #expect(Self.fingerprint(of: constraints.map(\.alternatives)) == 3_632_101_664_088_608_028)
    }
    
    @Test("a place lies where its lasting stays put it, and between them where its moves allow", arguments: readings)
    func readsPlaces(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a pair of a place's stays that fails travel in every history gives a reason", arguments: refusals)
    func refusesTravel(records: [String], reasons: [CheckReason]) throws {
        // Given
        let sut = TravelCheck(history: try TimeStage(canon: try fixture.canon(records)).history())
        
        // When
        let found = StageRefusal(reasons: sut.reasons())
        
        // Then
        #expect(found == StageRefusal(reasons: reasons))
    }
    
    @Test("a world in which every pair of a place's stays may be fine gives no travel reason", arguments: acceptances)
    func acceptsTravel(records: [String]) throws {
        // Given
        let sut = TravelCheck(history: try TimeStage(canon: try fixture.canon(records)).history())
        
        // When
        let found = sut.reasons()
        
        // Then
        #expect(found.isEmpty)
    }
    
    @Test("a place put inside a place it contains is refused at the time stage", arguments: cycles)
    func refusesCycles(records: [String], ids: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// An event starting in hour 0 of `day` that moves `entity` to `place`: it ends in the day granule `days` after,
    /// at its start where it is an instant, or else within that hour.
    private static func move(
        _ id: String,
        _ entity: String,
        to place: String,
        at day: Int,
        days: Int? = nil,
        isInstant: Bool = false,
        way: String? = nil
    ) -> String {
        let instant = isInstant ? #", "end": {"before": "\#(id)"}"# : ""
        let duration = days.map { #", "duration": {"day": \#($0)}"# } ?? instant
        let explained = way.map { #", "way": "\#($0)""# } ?? ""
        let effect = #"{"kind": "location", "entity": "\#(entity)", "place": "\#(place)"\#(explained)}"#
        
        return TimeFixture.event(id, #"\#(hour(day))\#(duration), "effects": [\#(effect)]"#)
    }
    
    /// An event within hour 0 of day 5 at `place`, with the ship taking part.
    private static func aboard(_ id: String, at place: String) -> String {
        TimeFixture.event(id, #"\#(hour(5)), "place": "\#(place)", "participants": [{"entity": "pl_ship"}]"#)
    }
    
    private static func located(_ entity: String, _ place: String, day: Int) -> String {
        let moment = #"{"at": {"year": 1, "month": 1, "day": \#(day)}}"#
        
        return #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    /// The `time` field placing an event in hour 0 of a day of month 1 of year 1.
    private static func hour(_ day: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day), "hour": 0}}"#
    }
    
    private static func reason(
        _ entity: String,
        _ stays: [String],
        gap: Int,
        isStrict: Bool,
        needed: Int,
        route: String?
    ) -> CheckReason {
        let bound = [
            JSONMember(name: "value", value: JSONValue(gap)),
            JSONMember(name: "strict", value: .bool(isStrict))
        ]
        
        return CheckReason(check: "travel", branch: nil, fields: [
            JSONMember(name: "entity", value: .string(entity)),
            JSONMember(name: "stays", value: .array(stays.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: bound))),
            JSONMember(name: "needed", value: JSONValue(needed)),
            JSONMember(name: "route", value: JSONValue(route))
        ])
    }
    
    /// An FNV-1a hash of the alternatives' descriptions, the same in every run.
    private static func fingerprint(of alternatives: [[[TimeAtom]]]) -> UInt64 {
        String(describing: alternatives).utf8.reduce(UInt64(14_695_981_039_346_656_037)) { hash, byte in
            (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
    }
}
