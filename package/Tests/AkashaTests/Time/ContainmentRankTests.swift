//
//  ContainmentRankTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// No history puts a place inside a place it contains: at an instant read, the places that move are ranked, a
/// position or stay inside another mover's tree ranking its place below that mover, so a ring has no placement.
@Suite("Containment Rank Tests")
struct ContainmentRankTests {
    // MARK: - Property
    private static let mark = TimeFixture.event("ev_mark", #""time": {"at": {"year": 1, "month": 1, "day": 10}}"#)
    /// Two ships, each with a cabin, both moving from day 5 to day 15, so their positions on day 10 are free.
    private static let moving = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "harbour", "kind": "place"}"#,
        #"{"type": "entity", "id": "ship_a", "kind": "place"}"#,
        #"{"type": "entity", "id": "cabin_a", "kind": "place", "within": "ship_a"}"#,
        #"{"type": "entity", "id": "ship_b", "kind": "place"}"#,
        #"{"type": "entity", "id": "cabin_b", "kind": "place", "within": "ship_b"}"#,
        voyage("ev_a_voy", of: "ship_a"),
        voyage("ev_b_voy", of: "ship_b"),
        mark
    ]
    /// Ship B put in ship A's cabin on day 3 and staying there, and ship A moving from day 5 to day 15.
    private static let boarded = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "harbour", "kind": "place"}"#,
        #"{"type": "entity", "id": "ship_a", "kind": "place"}"#,
        #"{"type": "entity", "id": "cabin_a", "kind": "place", "within": "ship_a"}"#,
        #"{"type": "entity", "id": "ship_b", "kind": "place"}"#,
        TimeFixture.event(
            "ev_b_board",
            #"\#(TimeFixture.day(3)), "effects": [{"kind": "location", "entity": "ship_b", "place": "cabin_a"}]"#
        ),
        voyage("ev_a_voy", of: "ship_a"),
        mark
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a ring of two positions, each ship in the other, has no placement")
    func positionRing() throws {
        // Given
        let records = Self.moving + [
            TimeFixture.statement("st_ab", Self.located("ship_a", "ship_b")),
            TimeFixture.statement("st_ba", Self.located("ship_b", "ship_a"))
        ]
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal != nil)
    }
    
    @Test("one ship's position in the other, with no link back, has a placement and is read true")
    func positionWithoutRing() throws {
        // Given
        let records = Self.moving + [TimeFixture.statement("st_ab", Self.located("ship_a", "ship_b"))]
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let truth = sut.supervaluation().truth(of: try fixture.proposition(Self.located("ship_a", "ship_b")))
        
        // Then
        _ = try sut.history()
        #expect(truth == .true)
    }
    
    @Test("a stay in a ship's cabin and that ship's free position outside rank as one order, and close no ring")
    func stayAndPosition() throws {
        // Given
        let records = Self.boarded + [TimeFixture.statement("st_a", Self.located("ship_a", "harbour"))]
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // When
        let truth = sut.supervaluation().truth(of: try fixture.proposition(Self.located("ship_a", "ship_b")))
        
        // Then
        _ = try sut.history()
        #expect(truth == .false)
    }
    
    @Test("solutions that differ only in the order of two ranks are listed once")
    func rankOnlyDifference() throws {
        // Given
        let (first, second) = (2, 3)
        let real = TimeConstraint([
            .difference(from: 1, to: 0, most: Bound(5)),
            .difference(from: 0, to: 1, most: Bound(0))
        ])
        let sut = TimeNetwork(nodeCount: 4, constraints: [
            real,
            Self.below(first, second, or: .difference(from: 0, to: 1, most: Bound(0))),
            Self.below(second, first, or: .difference(from: 0, to: 1, most: Bound(0)))
        ])
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1]))
        
        // Then
        #expect(solutions.count == 1)
    }
    
    @Test("a definition another child of which the bounds meet holds in every placement, and splits no solution")
    func metDefinition() throws {
        // Given
        let (first, second) = (2, 3)
        let real = TimeConstraint([
            .difference(from: 1, to: 0, most: Bound(10)),
            .difference(from: 0, to: 1, most: Bound(0))
        ])
        let sut = TimeNetwork(nodeCount: 4, constraints: [
            real,
            Self.below(first, second, or: .difference(from: 0, to: 1, most: Bound(0))),
            Self.below(second, first, or: .difference(from: 1, to: 0, most: Bound(-5)))
        ])
        
        // When
        let solutions = try #require(sut.exhaustiveSolutions()?.found(over: [1]))
        
        // Then
        #expect(solutions.count == 1)
    }
    
    @Test("ranks in a ring leave only the placements where another child holds instead")
    func rankRing() throws {
        // Given
        let (first, second) = (2, 3)
        let real = TimeConstraint([
            .difference(from: 1, to: 0, most: Bound(10)),
            .difference(from: 0, to: 1, most: Bound(10))
        ])
        let sut = TimeNetwork(nodeCount: 4, constraints: [
            real,
            Self.below(first, second, or: .difference(from: 0, to: 1, most: Bound(0))),
            Self.below(second, first, or: .difference(from: 1, to: 0, most: Bound(-5)))
        ]).solutions()
        
        // When
        let range = sut.distance(from: 0, to: 1)
        let pieces = sut.found(over: [1])?.map { $0.distance(from: 0, to: 1) } ?? []
        
        // Then
        #expect(range == DistanceRange(least: Bound(-10), most: Bound(10)))
        #expect(!pieces.isEmpty)
        #expect(pieces.allSatisfy { ($0.most?.value ?? 1) <= 0 || ($0.least?.value ?? 0) >= 5 })
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func voyage(_ id: String, of ship: String) -> String {
        let effect = #"{"kind": "location", "entity": "\#(ship)", "place": "harbour"}"#
        
        return TimeFixture.event(id, #"\#(TimeFixture.day(5)), "duration": {"day": 10}, "effects": [\#(effect)]"#)
    }
    
    private static func located(_ entity: String, _ place: String) -> String {
        #"{"located": {"entity": "\#(entity)", "place": "\#(place)", "at": {"event": "ev_mark", "point": "start"}}}"#
    }
    
    /// That the rank `rank` lies below `outer`, or that `other` holds: a definition of the two ranks.
    private static func below(_ rank: Int, _ outer: Int, or other: TimeAtom) -> TimeConstraint {
        TimeConstraint(
            formula: .any([.atom(.difference(from: outer, to: rank, most: Bound(0, isStrict: true))), .atom(other)]),
            defined: [rank, outer]
        )
    }
}
