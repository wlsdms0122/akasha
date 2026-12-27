//
//  WhereaboutsReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// `located` and `exists` read from a stage's position, which lies only at a place that exists there or somewhere no
/// record names.
@Suite("Whereabouts Reader Tests")
struct WhereaboutsReaderTests {
    // MARK: - Property
    private static let harborBuilt = #"{"kind": "exists", "entity": "pl_harbor"}"#
    private static let fortBuilt = #"{"kind": "exists", "entity": "pl_fort"}"#
    private static let fortFalls = #"{"kind": "exists", "entity": "pl_fort", "ends": true}"#
    private static let fortRebuilt = #"{"kind": "exists", "entity": "pl_fort", "from": "ev_fort_falls"}"#
    private static let sails = #"{"kind": "location", "entity": "pl_ship", "place": "pl_sea"}"#
    private static let mira = #""place": "pl_sea", "participants": [{"entity": "mira"}]"#
    private static let townFounded = #"{"kind": "exists", "entity": "pl_town"}"#
    private static let xBorn = #"{"kind": "exists", "entity": "pr_x"}"#
    /// A harbor built only in `br_b`, a fort that falls on day 2 and is rebuilt on day 4, mira at the sea on days 5
    /// and 15, and a ship with a cabin in it that sails from the sea on day 5 and reaches it again on day 15; a look on
    /// day 3 and one on day 10.
    private static let world = [
        TimeFixture.calendar,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        #"{"type": "entity", "id": "pl_sea", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_harbor", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_fort", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_ship", "kind": "place", "within": "pl_sea"}"#,
        #"{"type": "entity", "id": "pl_cabin", "kind": "place", "within": "pl_ship"}"#,
        TimeFixture.event(
            "ev_harbor_built",
            #"\#(TimeFixture.day(1)), "branches": ["br_b"], "effects": [\#(harborBuilt)]"#
        ),
        TimeFixture.event("ev_fort_built", #"\#(TimeFixture.day(1)), "effects": [\#(fortBuilt)]"#),
        TimeFixture.event("ev_fort_falls", #"\#(TimeFixture.day(2)), "effects": [\#(fortFalls)]"#),
        TimeFixture.event("ev_fort_rebuilt", #"\#(TimeFixture.day(4)), "effects": [\#(fortRebuilt)]"#),
        TimeFixture.event(
            "ev_voyage",
            #"\#(TimeFixture.day(5)), "end": {"at": {"year": 1, "month": 1, "day": 15}}, "effects": [\#(sails)]"#
        ),
        TimeFixture.event("ev_meet_a", #"\#(TimeFixture.day(5)), \#(mira)"#),
        TimeFixture.event("ev_meet_b", #"\#(TimeFixture.day(15)), \#(mira)"#),
        TimeFixture.event("ev_early", #""time": {"at": {"year": 1, "month": 1, "day": 3, "hour": 6}}"#),
        TimeFixture.event("ev_look", #""time": {"at": {"year": 1, "month": 1, "day": 10, "hour": 6}}"#)
    ]
    /// Three houses of a town founded at no recorded time, at a look the shed not in the inn nor the inn in the mill.
    private static let town = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "pr_x", "kind": "person"}"#,
        #"{"type": "entity", "id": "pl_town", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_inn", "kind": "place", "within": "pl_town"}"#,
        #"{"type": "entity", "id": "pl_mill", "kind": "place", "within": "pl_town"}"#,
        #"{"type": "entity", "id": "pl_shed", "kind": "place", "within": "pl_town"}"#,
        #"{"type": "event", "id": "ev_founding", "summary": "s", "effects": [\#(townFounded)]}"#,
        TimeFixture.event("ev_look", TimeFixture.day(12)),
        #"{"type": "statement", "id": "st_shed", "holds": {"not": \#(located("pl_shed", "pl_inn", at: "ev_look"))}}"#,
        #"{"type": "statement", "id": "st_inn", "holds": {"not": \#(located("pl_inn", "pl_mill", at: "ev_look"))}}"#
    ]
    /// A proposition, the branch it is read in, and its truth there.
    private static let readings: [(String, String, Truth)] = [
        (located("mira", "pl_harbor", at: "ev_look"), "br_a", .false),
        (located("mira", "pl_harbor", at: "ev_look"), "br_b", .open),
        (located("mira", "pl_fort", at: "ev_early"), "br_a", .false),
        (located("mira", "pl_fort", at: "ev_look"), "br_a", .open),
        (located("pl_ship", "pl_harbor", at: "ev_look"), "br_a", .false),
        (#"{"exists": {"entity": "pl_cabin", "at": "ev_look"}}"#, "br_a", .true)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a position lies at a place that exists there or somewhere no record names", arguments: readings)
    func readsExistingPosition(proposition: String, branch: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.world)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition), in: branch)
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a position a reading makes lies at a place that exists there in each history, its stage holding it or not")
    func allowsMadePositionOutsideStage() throws {
        // Given
        let born = TimeFixture.event("ev_x_born", #"\#(TimeFixture.day(10)), "effects": [\#(Self.xBorn)]"#)
        let records = Self.world + [#"{"type": "entity", "id": "pr_x", "kind": "person"}"#, born]
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        let proposition = try fixture.proposition(Self.located("pr_x", "pl_sea", at: "ev_look"))
        let harbor = try #require(sut.places.firstIndex(of: "pl_harbor")) + 1
        let fort = try #require(sut.places.firstIndex(of: "pl_fort")) + 1
        
        // When
        let admits = try sut.side(of: proposition, isNegated: true, in: "br_a") { side in
            let position = try #require(side.choices.compactMap { _, choice -> Int? in
                guard case let .position(_, _, node) = choice else { return nil }
                
                return node
            }.first)
            
            return (
                harbor: try side.admits(ChoiceTable.position(position, in: harbor...harbor, isNegated: false)),
                fort: try side.admits(ChoiceTable.position(position, in: fort...fort, isNegated: false))
            )
        }
        
        // Then
        #expect(!admits.harbor)
        #expect(admits.fort)
    }
    
    @Test("a side has the positions that a reading a record put off reads, each by the node the readings read")
    func readsPositionsRecordPutOff() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.town)).supervaluation()
        let proposition = try fixture.proposition(Self.located("pr_x", "pl_town", at: "ev_look"))
        let places = try ["pl_inn", "pl_mill"].map { try #require(sut.places.firstIndex(of: $0)) + 1 }
        
        // When
        let (placed, admits) = try sut.side(of: proposition, isNegated: true, in: nil) { side in
            let positions = side.choices.compactMap { _, choice -> (key: StageKey, node: Int)? in
                guard case let .position(key, _, node) = choice else { return nil }
                
                return (key: key, node: node)
            }
            let shed = try #require(positions.first { $0.key.entity == "pl_shed" })
            let given = sut.givingPosition(of: shed.key, at: Anchor(event: "ev_look", point: .start), in: nil)
            
            return (positions.map(\.key.entity), try places.map { place in
                try side.admits(given + [ChoiceTable.position(shed.node, in: place...place, isNegated: false)])
            })
        }
        
        // Then
        #expect(Set(placed) == ["pr_x", "pl_inn", "pl_mill", "pl_shed"])
        #expect(admits == [false, true])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func located(_ entity: String, _ place: String, at anchor: String) -> String {
        #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": "\#(anchor)"}}"#
    }
}
