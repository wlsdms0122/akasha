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
    static let world = [TimeFixture.calendar] + [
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
    static let ship = world + [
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
    static func city(branches: String? = nil) -> [String] {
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
    
    /// The ship sails between the harbors six times, ten days each from day 10, every twenty days; Mira dines in the
    /// cabin on day 112, two days out of harbor B, and toasts there on day 125, back in harbor A.
    static let voyages = world + (0..<6).map { index in
        let harbor = index % 2 == 0 ? "pl_harbor_b" : "pl_harbor_a"
        
        return move("ev_voyage_\(index)", "pl_ship", to: harbor, at: 10 + 20 * index, days: 10)
    } + [
        visit("ev_dinner", "mira", at: "pl_cabin", day: 112),
        visit("ev_toast", "mira", at: "pl_cabin", day: 125)
    ]
    /// Riverton is ceded to kingdom B within hour 0 of day 300, which may take no time.
    static let cession = world + [TimeFixture.event("ev_cede", #"\#(hour(300)), "effects": [\#(ceding)]"#)]
    /// The ship is towed to harbor B from day 10 to day 20 and drifts into kingdom B from day 12 to day 14: the drift
    /// started after the tow, so the tow does not end its stay, and from day 20 both stays hold.
    static let tow = world + [
        move("ev_tow", "pl_ship", to: "pl_harbor_b", at: 10, days: 10),
        move("ev_drift", "pl_ship", to: "pl_kingdom_b", at: 12, days: 2),
        visit("ev_toast", "mira", at: "pl_cabin", day: 22)
    ]
    
    /// The ship of `ship` without its meals, with harbor A gone from day 8, two days before the ship sails from it, and
    /// a look on days 9, 12 and 25: the ship still lies in harbor A, is between its stays, and lies in harbor B.
    static let sunken = world + [
        move("ev_voyage", "pl_ship", to: "pl_harbor_b", at: 10, days: 10),
        TimeFixture.event("ev_sinks", #"\#(hour(8)), "effects": [\#(sinking)]"#),
        TimeFixture.event("ev_look_9", hour(9)),
        TimeFixture.event("ev_look_12", hour(12)),
        TimeFixture.event("ev_look_25", hour(25))
    ]
    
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
        (ship, located("pl_ship", "pl_ship", at: nil), .true),
        // Many moves: one truth node for each lasting stay keeps the reading linear and decided.
        (voyages, located("mira", "pl_kingdom_a", at: "ev_toast"), .true),
        (voyages, located("mira", "pl_kingdom_b", at: "ev_toast"), .false),
        (voyages, located("mira", "pl_harbor_a", at: "ev_dinner"), .false),
        // At the cession's start Riverton lies in kingdom A; at its end in kingdom B, and in kingdom A too where the
        // cession takes no time, as both stays hold that instant.
        (cession, located("pl_riverton", "pl_kingdom_a", at: "ev_cede"), .true),
        (cession, located("pl_riverton", "pl_kingdom_b", at: ending("ev_cede")), .true),
        (cession, located("pl_riverton", "pl_kingdom_a", at: ending("ev_cede")), .open),
        // Overlapping stays: the tow's stay in harbor B holds while the drift's in kingdom B does.
        (tow, located("mira", "pl_harbor_b", at: "ev_toast"), .true),
        // Over an hour: the toast shares an instant with the ship's stay in harbor B, so Mira is in kingdom B then;
        // the tree's stay in the forest misses the council, so the tree may lie outside kingdom A all hour.
        (ship, located("mira", "pl_kingdom_b", at: within(22)), .true),
        (tree(council: 105), located("elder", "pl_kingdom_a", at: within(105)), .open),
        // The cabin exists where the places the ship lies in then exist: not while it lies in the sunken harbor, and
        // where it lies in harbor B; between its stays the ship may lie in a place that exists or one that does not.
        (sunken, existing("pl_cabin", at: "ev_look_9"), .false),
        (sunken, existing("pl_cabin", at: "ev_look_25"), .true),
        (sunken, existing("pl_cabin", at: "ev_look_12"), .undecided)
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
        ),
        // A dinner in the cabin while the ship lies in harbor A, after the harbor is gone. Dropping the voyage frees
        // only its time, so the ship may then have reached harbor B before the dinner: the voyage is in the set.
        (sunken + [visit("ev_dinner", "mira", at: "pl_cabin", day: 9)], ["ev_dinner", "ev_sinks", "ev_voyage"])
    ]
    /// Worlds with a history: a dinner in the cabin after the ship left the sunken harbor.
    private static let acceptances: [[String]] = [
        sunken + [visit("ev_dinner", "mira", at: "pl_cabin", day: 12)]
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
    
    @Test("a place in a moving place may lie where the places that hold it then exist", arguments: acceptances)
    func acceptsWorlds(records: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_dinner", .start)) != nil)
    }
    
    // MARK: - Public
    static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// An event starting in hour 0 of `day` that moves `entity` to `place` and ends in the day granule `days` after,
    /// or within that hour.
    static func move(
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
    static func visit(_ id: String, _ entity: String, at place: String, day: Int) -> String {
        TimeFixture.event(id, #"\#(hour(day)), "place": "\#(place)", "participants": [{"entity": "\#(entity)"}]"#)
    }
    
    /// The `time` field placing an event in hour 0 of a day counted from day 1 of year 1.
    static func hour(_ day: Int) -> String {
        #""time": {"at": \#(String(date(day).dropLast())), "hour": 0}}"#
    }
    
    /// Day `day` counted from day 1 of year 1, in years of months of 31, 28 and 31 days.
    static func date(_ day: Int) -> String {
        let index = day - 1
        let inYear = index % 90
        let (month, inMonth) = inYear < 31 ? (1, inYear) : inYear < 59 ? (2, inYear - 31) : (3, inYear - 59)
        
        return #"{"year": \#(index / 90 + 1), "month": \#(month), "day": \#(inMonth + 1)}"#
    }
    
    // MARK: - Private
    /// The `location` effect that cedes Riverton to kingdom B.
    private static var ceding: String {
        #"{"kind": "location", "entity": "pl_riverton", "place": "pl_kingdom_b", "way": "ceded by treaty"}"#
    }
    
    /// The `exists` effect that ends harbor A.
    private static var sinking: String {
        #"{"kind": "exists", "entity": "pl_harbor_a", "ends": true}"#
    }
    
    /// An event in hour 0 of day 5 at the dock, with the ship taking part and Mira in its cabin.
    private static var docking: String {
        let participants = #"[{"entity": "pl_ship"}, {"entity": "mira", "place": "pl_cabin"}]"#
        
        return TimeFixture.event("ev_dock", #"\#(hour(5)), "place": "pl_dock", "participants": \#(participants)"#)
    }
    
    /// `located` at an event, an anchor or a time, or at day 5 without one.
    private static func located(_ entity: String, _ place: String, at event: String?) -> String {
        let given = event.map { $0.hasPrefix("{") ? $0 : #""\#($0)""# }
        let moment = given ?? #"{"at": \#(date(5))}"#
        
        return #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    /// Hour 0 of day `day`, as a time.
    private static func within(_ day: Int) -> String {
        #"{"at": \#(String(date(day).dropLast())), "hour": 0}}"#
    }
    
    /// `exists` at an event.
    private static func existing(_ entity: String, at event: String) -> String {
        #"{"exists": {"entity": "\#(entity)", "at": "\#(event)"}}"#
    }
    
    /// The end of the event, as an anchor.
    private static func ending(_ event: String) -> String {
        #"{"event": "\#(event)", "point": "end"}"#
    }
    
    private static func branched(_ branch: String, _ proposition: String) -> String {
        #"{"in": "\#(branch)", "holds": \#(proposition)}"#
    }
}
