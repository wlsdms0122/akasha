//
//  ContainmentTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Containment in time (AKASHA-4, Event fields read here): what contains a place at an instant is where it is then, so
/// those in a ship, a walking tree or a ceded city go with it.
@Suite("Containment Tests")
struct ContainmentTests {
    // MARK: - Property
    /// The ship lies in harbor A, inside kingdom A, beside the dock, and holds a cabin; harbor B lies in kingdom B, and
    /// the strait between the harbors takes four days. The tree, with its hollow, lies in the forest of kingdom A,
    /// twenty days from the plains of kingdom B, and Riverton in kingdom A.
    private static let world = [TimeFixture.calendar] + [
        place("pl_world", within: nil),
        place("pl_kingdom_a", within: "pl_world"),
        place("pl_harbor_a", within: "pl_kingdom_a"),
        place("pl_dock", within: "pl_harbor_a"),
        place("pl_ship", within: "pl_harbor_a"),
        place("pl_cabin", within: "pl_ship"),
        place("pl_forest", within: "pl_kingdom_a"),
        place("pl_tree", within: "pl_forest"),
        place("pl_hollow", within: "pl_tree"),
        place("pl_riverton", within: "pl_kingdom_a"),
        place("pl_kingdom_b", within: "pl_world"),
        place("pl_harbor_b", within: "pl_kingdom_b"),
        place("pl_plains", within: "pl_kingdom_b"),
        place("pl_sea", within: "pl_world"),
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        #"{"type": "entity", "id": "elder", "kind": "person"}"#,
        #"{"type": "entity", "id": "oren", "kind": "person"}"#,
        #"{"type": "route", "id": "rt_strait", "a": "pl_harbor_a", "b": "pl_harbor_b", "travel": {"day": 4}}"#,
        #"{"type": "route", "id": "rt_trail", "a": "pl_forest", "b": "pl_plains", "travel": {"day": 20}}"#
    ]
    /// The ship sails to harbor B from day 10 to day 20; Mira dines in the cabin on day 12 and toasts there on day 22.
    private static let ship = world + [
        move("ev_voyage", "pl_ship", to: "pl_harbor_b", at: 10, days: 10),
        visit("ev_dinner", "mira", at: "pl_cabin", day: 12),
        visit("ev_toast", "mira", at: "pl_cabin", day: 22)
    ]
    /// The tree walks to the plains from day 100 to day 130, with the elder in its hollow on day 105 or `council`.
    private static func tree(council: Int) -> [String] {
        world + [
            move("ev_walk", "pl_tree", to: "pl_plains", at: 100, days: 30),
            visit("ev_council", "elder", at: "pl_hollow", day: council)
        ]
    }
    /// Riverton is ceded to kingdom B from day 300 to day 301, between Oren's fair on day 200 and census on day 400,
    /// in every branch or in `br_a` alone.
    private static func city(branches: String? = nil) -> [String] {
        let held = branches.map { #", "branches": [\#($0)]"# } ?? ""
        let treaty = move("ev_treaty", "pl_riverton", to: "pl_kingdom_b", at: 300, days: 1, way: "ceded by treaty")
        
        return world + (branches == nil ? [] : [
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#
        ]) + [
            String(treaty.dropLast()) + held + "}",
            visit("ev_fair", "oren", at: "pl_riverton", day: 200),
            visit("ev_census", "oren", at: "pl_riverton", day: 400)
        ]
    }
    
    /// Worlds, a `located` asked of them, and its truth.
    private static let readings: [([String], String, Truth)] = [
        // The ship lies in harbor B from the end of the voyage.
        (ship, located("mira", "pl_kingdom_b", at: "ev_toast"), .true),
        // Between its stays the ship is where its position puts it.
        (ship, located("mira", "pl_kingdom_a", at: "ev_dinner"), .open),
        // Two days out of harbor A, the strait's four days keep it from harbor B.
        (ship, located("mira", "pl_harbor_b", at: "ev_dinner"), .false),
        (ship, located("mira", "pl_ship", at: "ev_dinner"), .true),
        // Five days out of the forest, the trail's twenty keep the tree from the plains.
        (tree(council: 105), located("elder", "pl_plains", at: "ev_council"), .false),
        (tree(council: 105), located("elder", "pl_kingdom_a", at: "ev_council"), .open),
        // Fifteen days from the plains, kingdom A is still open: no route serves kingdom A and the plains.
        (tree(council: 115), located("elder", "pl_kingdom_a", at: "ev_council"), .open),
        (city(), located("oren", "pl_kingdom_a", at: "ev_fair"), .true),
        (city(), located("oren", "pl_kingdom_a", at: "ev_census"), .false),
        (city(), located("oren", "pl_kingdom_b", at: "ev_census"), .true),
        // Ceded in one branch only, Riverton lies in kingdom B at the census there and in kingdom A in the other.
        (city(branches: #""br_a""#), branched("br_a", located("oren", "pl_kingdom_b", at: "ev_census")), .true),
        (city(branches: #""br_a""#), branched("br_b", located("oren", "pl_kingdom_a", at: "ev_census")), .true),
        (city(branches: #""br_a""#), branched("br_b", located("oren", "pl_kingdom_b", at: "ev_census")), .false),
        // While the ship takes part at the dock, those in its cabin are at the dock.
        (world + [docking], located("mira", "pl_dock", at: "ev_dock"), .true),
        (world + [docking], located("mira", "pl_harbor_a", at: "ev_dock"), .true),
        (world, located("pl_ship", "pl_ship", at: nil), .true),
        (ship, located("pl_ship", "pl_ship", at: nil), .true)
    ]
    /// Worlds refused at the time stage, and the records refused.
    private static let refusals: [([String], [String])] = [
        // The hollow exists only where the tree that holds it does.
        (
            tree(council: 105) + [
                TimeFixture.event(
                    "ev_tree_falls",
                    #"\#(hour(200)), "effects": [{"kind": "exists", "entity": "pl_tree", "ends": true}]"#
                ),
                TimeFixture.event("ev_rite", #"\#(hour(210)), "place": "pl_hollow""#)
            ],
            ["ev_rite", "ev_tree_falls"]
        ),
        // Harbor A is moved into the cabin of the ship that lies in it.
        (world + [move("ev_lift", "pl_harbor_a", to: "pl_cabin", at: 5)], ["ev_lift"]),
        // The sea is moved into the ship's cabin after the ship was moved into the sea.
        (
            world + [
                move("ev_sail", "pl_ship", to: "pl_sea", at: 5),
                move("ev_flood", "pl_sea", to: "pl_cabin", at: 8)
            ],
            ["ev_flood", "ev_sail"]
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a place contains at an instant what is in it then", arguments: readings)
    func readsContainment(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a place put where it cannot exist, or inside itself, is refused", arguments: refusals)
    func refusesWorlds(records: [String], ids: [String]) throws {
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
    
    /// An event starting in hour 0 of `day` that moves `entity` to `place` and ends in the day granule `days` after,
    /// or within that hour.
    private static func move(
        _ id: String,
        _ entity: String,
        to place: String,
        at day: Int,
        days: Int? = nil,
        way: String? = nil
    ) -> String {
        let duration = days.map { #", "duration": {"day": \#($0)}"# } ?? ""
        let explained = way.map { #", "way": "\#($0)""# } ?? ""
        let effect = #"{"kind": "location", "entity": "\#(entity)", "place": "\#(place)"\#(explained)}"#
        
        return TimeFixture.event(id, #"\#(hour(day))\#(duration), "effects": [\#(effect)]"#)
    }
    
    /// An event within hour 0 of `day` at `place`, with `entity` taking part.
    private static func visit(_ id: String, _ entity: String, at place: String, day: Int) -> String {
        TimeFixture.event(id, #"\#(hour(day)), "place": "\#(place)", "participants": [{"entity": "\#(entity)"}]"#)
    }
    
    /// An event in hour 0 of day 5 at the dock, with the ship taking part and Mira in its cabin.
    private static var docking: String {
        let participants = #"[{"entity": "pl_ship"}, {"entity": "mira", "place": "pl_cabin"}]"#
        
        return TimeFixture.event("ev_dock", #"\#(hour(5)), "place": "pl_dock", "participants": \#(participants)"#)
    }
    
    /// `located` at an event, or at day 5 without one.
    private static func located(_ entity: String, _ place: String, at event: String?) -> String {
        let moment = event.map { #""\#($0)""# } ?? #"{"at": \#(date(5))}"#
        
        return #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    private static func branched(_ branch: String, _ proposition: String) -> String {
        #"{"in": "\#(branch)", "holds": \#(proposition)}"#
    }
    
    /// The `time` field placing an event in hour 0 of a day counted from day 1 of year 1.
    private static func hour(_ day: Int) -> String {
        #""time": {"at": \#(String(date(day).dropLast())), "hour": 0}}"#
    }
    
    /// Day `day` counted from day 1 of year 1, in years of months of 31, 28 and 31 days.
    private static func date(_ day: Int) -> String {
        let index = day - 1
        let inYear = index % 90
        let (month, inMonth) = inYear < 31 ? (1, inYear) : inYear < 59 ? (2, inYear - 31) : (3, inYear - 59)
        
        return #"{"year": \#(index / 90 + 1), "month": \#(month), "day": \#(inMonth + 1)}"#
    }
}
