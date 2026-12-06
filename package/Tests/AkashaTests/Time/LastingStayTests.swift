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
    /// Seven voyages within an hour each, four days apart, the odd ones to harbor B and the even ones back to harbor A.
    private static let voyages = world + (1...7).map { index in
        move("ev_voyage_\(index)", "pl_ship", to: index % 2 == 1 ? "pl_harbor_b" : "pl_harbor_a", at: 4 * index - 2)
    }
    
    /// Worlds, a `located` of a place asked of them, and its truth.
    private static let readings: [([String], String, Truth)] = [
        (voyages, located("pl_ship", "pl_harbor_a", day: 25), .true),
        (voyages, located("pl_ship", "pl_harbor_b", day: 28), .true),
        (voyages, located("pl_ship", "pl_harbor_a", day: 28), .false)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world in which no place has a stay of its own builds the constraints and nodes it built before")
    func keepsWorldsWithoutMovers() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.still))
        
        // When
        let constraints = sut.constraints
        let nodes = sut.network().nodeCount
        
        // Then
        #expect(constraints.count == 10)
        #expect(nodes == 13)
        #expect(Self.fingerprint(of: constraints.map { Self.alternatives(of: $0.formula) }) == 3_632_101_664_088_608_028)
    }
    
    @Test("a place lies where its lasting stays put it, and between them where its moves allow", arguments: readings)
    func readsPlaces(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    /// An event within hour 0 of `day` that moves `entity` to `place`.
    private static func move(_ id: String, _ entity: String, to place: String, at day: Int) -> String {
        let effect = #"{"kind": "location", "entity": "\#(entity)", "place": "\#(place)"}"#
        
        return TimeFixture.event(id, #"\#(hour(day)), "effects": [\#(effect)]"#)
    }
    
    private static func located(_ entity: String, _ place: String, day: Int) -> String {
        let moment = #"{"at": {"year": 1, "month": 1, "day": \#(day)}}"#
        
        return #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    /// The `time` field placing an event in hour 0 of a day of month 1 of year 1.
    private static func hour(_ day: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day), "hour": 0}}"#
    }
    
    /// The formula multiplied out into the atoms of each way it holds, conjunctions in the order written.
    private static func alternatives(of formula: TimeFormula) -> [[TimeAtom]] {
        switch formula {
        case let .atom(atom):
            return [[atom]]
            
        case let .conjunction(children):
            return children.reduce([[]]) { result, child in
                let ways = alternatives(of: child)
                
                return result.flatMap { prefix in ways.map { prefix + $0 } }
            }
            
        case let .disjunction(children):
            return children.flatMap(alternatives)
        }
    }
    
    /// An FNV-1a hash of the alternatives' descriptions, the same in every run.
    private static func fingerprint(of alternatives: [[[TimeAtom]]]) -> UInt64 {
        String(describing: alternatives).utf8.reduce(UInt64(14_695_981_039_346_656_037)) { hash, byte in
            (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
    }
}
