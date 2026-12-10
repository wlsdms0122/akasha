//
//  PositionBookTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The positions of free movers readings of `located` read at instants other than their own.
@Suite("Position Book Tests")
struct PositionBookTests {
    // MARK: - Property
    /// A ship moved on day 3, mira on day 1 and day 5, and a statement that reads where mira is at the end of day 5.
    private static let records = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "pl_harbor", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_ship", "kind": "place", "within": "pl_harbor"}"#,
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "place": "pl_ship", "participants": [{"entity": "mira"}]"#),
        TimeFixture.event(
            "ev_sail",
            #"\#(TimeFixture.day(3)), "effects": [{"kind": "location", "entity": "pl_ship", "place": "pl_harbor"}]"#
        ),
        TimeFixture.event("ev_b", #"\#(TimeFixture.day(5)), "place": "pl_ship", "participants": [{"entity": "mira"}]"#),
        TimeFixture.statement(
            "st_b",
            #"{"located": {"entity": "mira", "place": "pl_ship", "at": {"event": "ev_b", "point": "end"}}}"#
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two readings of a stage at one instant read one position, with one agreement")
    func readsOneInstantOnce() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        
        // When
        let first = read.sut.position(of: read.ship, at: node, own: nil)
        let second = read.sut.position(of: read.ship, at: node, own: nil)
        
        // Then
        #expect(first.node == second.node)
        #expect(described(first.agreement) == described(second.agreement))
    }
    
    @Test("a position agrees with the reading's own position, which the book does not keep")
    func agreesWithOwn() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        let own = (node: read.table.node(.event("ev_a", .end)), positions: [read.ship: read.table.makeNode()])
        let ownPosition = try #require(own.positions[read.ship])
        
        // When
        let owned = read.sut.position(of: read.ship, at: node, own: own)
        let other = read.sut.position(of: read.ship, at: node, own: nil)
        let atOwn = read.sut.position(of: read.ship, at: own.node, own: own)
        
        // Then
        let withOwn = agreement(node, owned.node, own.node, ownPosition)
        #expect(owned.node == other.node)
        #expect(described(owned.agreement) == described(other.agreement.and(withOwn)))
        #expect(atOwn.node == ownPosition)
        #expect(described(atOwn.agreement) == described(.always))
    }
    
    @Test("an event's point the records read reads their position, which agrees with no other")
    func readsRecordsPosition() throws {
        // Given
        let read = try reading()
        let point = TimePoint.event("ev_b", .end)
        
        // When
        let position = read.sut.position(of: read.ship, at: read.table.node(point), own: nil)
        
        // Then
        #expect(position.node == read.choices.position(of: read.ship, at: point))
        #expect(described(position.agreement) == described(.always))
    }
    
    @Test("a position agrees with each read before it: their instants differ, or they are one place")
    func agreesAtOneInstant() throws {
        // Given
        let read = try reading()
        let start = read.table.node(.event("ev_a", .start))
        let end = read.table.node(.event("ev_a", .end))
        let anchor = TimePoint.event("ev_b", .end)
        let anchored = (node: read.table.node(anchor), position: read.choices.position(of: read.ship, at: anchor))
        
        // When
        let first = read.sut.position(of: read.ship, at: start, own: nil)
        let second = read.sut.position(of: read.ship, at: end, own: nil)
        
        // Then
        let withAnchor = agreement(end, second.node, anchored.node, anchored.position)
        let withFirst = agreement(end, second.node, start, first.node)
        #expect(first.node != second.node)
        let firstWithAnchor = agreement(start, first.node, anchored.node, anchored.position)
        #expect(described(first.agreement) == described(TimeConstraint.always.and(firstWithAnchor)))
        #expect(described(second.agreement) == described(TimeConstraint.always.and(withAnchor).and(withFirst)))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A book over the records' choices, the ship's one stage, and what it reads.
    private func reading() throws -> (sut: PositionBook, ship: StageKey, table: PointTable, choices: ChoiceTable) {
        let canon = try fixture.canon(Self.records)
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let containment = PlaceContainment(canon: canon)
        let choices = ChoiceTable(canon: canon, map: map, table: table, movers: containment.free)
        let ship = try #require(map.stages(meant: "pl_ship", stage: nil, at: nil).first)
        let sut = PositionBook(choices: choices, table: table)
        
        return (sut: sut, ship: ship, table: table, choices: choices)
    }
    
    /// That the instants differ, or are one and the positions too, as the book writes it.
    private func agreement(_ node: Int, _ position: Int, _ other: Int, _ otherPosition: Int) -> TimeConstraint {
        TimeConstraint(alternatives: [
            [.difference(from: node, to: other, most: Bound(0, isStrict: true))],
            [.difference(from: other, to: node, most: Bound(0, isStrict: true))],
            [
                .difference(from: node, to: other, most: Bound(0)),
                .difference(from: other, to: node, most: Bound(0)),
                .difference(from: position, to: otherPosition, most: Bound(0)),
                .difference(from: otherPosition, to: position, most: Bound(0))
            ]
        ])
    }
    
    /// The formula, as text: atoms have no equality of their own.
    private func described(_ constraint: TimeConstraint) -> String {
        "\(constraint.formula)"
    }
}
