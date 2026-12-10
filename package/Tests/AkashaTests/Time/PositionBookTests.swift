//
//  PositionBookTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The positions of free movers every reading of `located` reads, at its own instant too.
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
        let first = try #require(read.sut.position(of: read.ship, at: node, anchor: nil, in: nil))
        let second = try #require(read.sut.position(of: read.ship, at: node, anchor: nil, in: nil))
        
        // Then
        #expect(first.node == second.node)
        #expect(described(first.agreement) == described(second.agreement))
    }
    
    @Test("an event's point the records read reads their position, which agrees with no other")
    func readsRecordsPosition() throws {
        // Given
        let read = try reading()
        let point = TimePoint.event("ev_b", .end)
        let node = read.table.node(point)
        
        // When
        let anchored = try #require(read.sut.position(of: read.ship, at: node, anchor: point, in: nil))
        let unanchored = try #require(read.sut.position(of: read.ship, at: node, anchor: nil, in: nil))
        
        // Then
        #expect(anchored.node == read.choices.position(of: read.ship, at: point))
        #expect(unanchored.node == anchored.node)
        #expect(described(anchored.agreement) == described(.always))
    }
    
    @Test("an anchor no record reads gives a choice the log notes, which agrees with the position read at its point")
    func choosesAtUnreadAnchor() throws {
        // Given
        let read = try reading()
        let point = TimePoint.event("ev_a", .start)
        let node = read.table.node(point)
        let first = try #require(read.sut.position(of: read.ship, at: node, anchor: nil, in: nil))
        
        // When
        let noted = read.choices.noting { read.sut.position(of: read.ship, at: node, anchor: point, in: nil) }
        
        // Then
        let chosen = try #require(noted.result)
        guard case let .position(key, at, made)? = noted.made.first else {
            Issue.record("no position choice noted")
            return
        }
        
        #expect(noted.made.count == 1)
        #expect(key == read.ship && at == point && made == chosen.node)
        #expect(chosen.node != first.node)
        let withAnchor = agreement(node, chosen.node, read.anchored.node, read.anchored.position)
        let withFirst = agreement(node, chosen.node, node, first.node)
        #expect(described(chosen.agreement) == described(TimeConstraint.always.and(withAnchor).and(withFirst)))
    }
    
    @Test("a position agrees with each read before it: their instants differ, or they are one place")
    func agreesAtOneInstant() throws {
        // Given
        let read = try reading()
        let start = read.table.node(.event("ev_a", .start))
        let end = read.table.node(.event("ev_a", .end))
        
        // When
        let first = try #require(read.sut.position(of: read.ship, at: start, anchor: nil, in: nil))
        let second = try #require(read.sut.position(of: read.ship, at: end, anchor: nil, in: nil))
        
        // Then
        let firstWithAnchor = agreement(start, first.node, read.anchored.node, read.anchored.position)
        let withAnchor = agreement(end, second.node, read.anchored.node, read.anchored.position)
        let withFirst = agreement(end, second.node, start, first.node)
        #expect(first.node != second.node)
        #expect(described(first.agreement) == described(TimeConstraint.always.and(firstWithAnchor)))
        #expect(described(second.agreement) == described(TimeConstraint.always.and(withAnchor).and(withFirst)))
    }
    
    @Test("readings in one scope read one position at one instant, and the next scope reads none of its entries")
    func dropsScopeEntries() throws {
        // Given
        let read = try reading()
        let start = read.table.node(.event("ev_a", .start))
        let end = read.table.node(.event("ev_a", .end))
        
        // When
        let scope = read.sut.scoped {
            (
                first: read.sut.position(of: read.ship, at: start, anchor: nil, in: nil),
                second: read.sut.position(of: read.ship, at: start, anchor: nil, in: nil)
            )
        }
        let next = read.sut.scoped { read.sut.position(of: read.ship, at: end, anchor: nil, in: nil) }
        
        // Then
        let first = try #require(scope.first)
        let second = try #require(scope.second)
        let later = try #require(next)
        let withAnchor = agreement(end, later.node, read.anchored.node, read.anchored.position)
        #expect(first.node == second.node)
        #expect(described(later.agreement) == described(TimeConstraint.always.and(withAnchor)))
    }
    
    @Test("a stage of an entity no location effect moves has no position in the book")
    func readsNoneOfOthers() throws {
        // Given
        let read = try reading()
        let mira = StageKey(entity: "mira", start: nil)
        
        // When
        let position = read.sut.position(of: mira, at: read.table.node(.event("ev_a", .start)), anchor: nil, in: nil)
        
        // Then
        #expect(position == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A book over the records' choices, the ship's one stage, and its position the records read at the end of `ev_b`.
    private func reading() throws -> (
        sut: PositionBook,
        ship: StageKey,
        table: PointTable,
        choices: ChoiceTable,
        anchored: (node: Int, position: Int)
    ) {
        let canon = try fixture.canon(Self.records)
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let containment = PlaceContainment(canon: canon)
        let choices = ChoiceTable(canon: canon, map: map, table: table, movers: containment.free)
        let ship = try #require(map.stages(meant: "pl_ship", stage: nil, at: nil).first)
        let sut = PositionBook(choices: choices, table: table, free: containment.free)
        let anchor = TimePoint.event("ev_b", .end)
        let anchored = (node: table.node(anchor), position: choices.position(of: ship, at: anchor))
        
        return (sut: sut, ship: ship, table: table, choices: choices, anchored: anchored)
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
