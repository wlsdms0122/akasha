//
//  LastingStayTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The lasting stays of places: where a place lies, the moves that take it elsewhere, and the checks they meet.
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
        #expect(nodes == 14)
        #expect(
            Self.fingerprint(of: constraints.map { Self.alternatives(of: $0.formula) }) == 14_644_027_322_019_773_441
        )
    }
    
    @Test("a stay by within in a place that ends lasts over that place's stage and makes no node of its own")
    func endsWithItsPlace() throws {
        // Given
        let fallen = #"{"kind": "exists", "entity": "town", "ends": true}"#
        let canon = try fixture.canon(Self.still + [
            TimeFixture.event("ev_fall", #"\#(TimeFixture.day(8)), "effects": [\#(fallen)]"#)
        ])
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let sut = StayTable(canon: canon, table: table, map: map, containment: PlaceContainment(canon: canon))
        
        // When
        let stays = sut.whereabouts(of: StageKey(entity: "inn", start: nil), in: map)
        
        // Then
        #expect(stays.map(\.place) == ["town"])
        #expect(stays.map(\.to) == [map.frames[StageKey(entity: "town", start: nil)]?.stop])
        #expect(stays.allSatisfy { !$0.mayBeEmpty })
    }
    
    @Test("a stay in a place that comes back lies over each of its stages")
    func liesOverEachStageOfItsPlace() throws {
        // Given
        let fallen = #"{"kind": "exists", "entity": "town", "ends": true}"#
        let rebuilt = #"{"kind": "exists", "entity": "town", "from": "ev_fall"}"#
        let sut = TimePhase(canon: try fixture.canon(Self.still + [
            TimeFixture.event("ev_fall", #"\#(TimeFixture.day(8)), "effects": [\#(fallen)]"#),
            TimeFixture.event("ev_rebuilt", #"\#(TimeFixture.day(12)), "effects": [\#(rebuilt)]"#)
        ])).supervaluation()
        
        // When
        let truths = try [5, 10, 15].map { day in
            sut.truth(of: try fixture.proposition(Self.located("inn", "town", day: day)))
        }
        
        // Then
        #expect(truths == [.true, .false, .true])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
    
    private static func located(_ entity: String, _ place: String, day: Int) -> String {
        let moment = #"{"at": {"year": 1, "month": 1, "day": \#(day)}}"#
        
        return #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": \#(moment)}}"#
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
