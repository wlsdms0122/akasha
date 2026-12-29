//
//  PositionBookTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The positions every reading of `located` reads, at its own instant too, and the rules that bind them.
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
    
    /// A statement that reads where mira is at the start of `ev_a`.
    private static let atStart = TimeFixture.statement(
        "st_a",
        #"{"located": {"entity": "mira", "place": "pl_ship", "at": {"event": "ev_a", "point": "start"}}}"#
    )
    
    /// That each position is the place numbered 1.
    private let inFirstPlace = PositionRule { _, _, position in
        DefinitionalForm(ChoiceTable.position(position, in: 1...1, isNegated: false))
    }
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two readings of a stage at one instant read one position, with one agreement")
    func readsOneInstantOnce() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        
        // When
        let first = try #require(position(read.sut, read.ship, at: node, anchor: nil))
        let second = try #require(position(read.sut, read.ship, at: node, anchor: nil))
        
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
        let anchored = try #require(position(read.sut, read.ship, at: node, anchor: point))
        let unanchored = try #require(position(read.sut, read.ship, at: node, anchor: nil))
        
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
        let first = try #require(position(read.sut, read.ship, at: node, anchor: nil))
        
        // When
        let noted = read.choices.noting { position(read.sut, read.ship, at: node, anchor: point) }
        
        // Then
        let chosen = try #require(noted.result)
        guard case let .position(key, at, made)? = noted.read.first?.choice else {
            Issue.record("no position choice noted")
            return
        }
        
        #expect(noted.read.count == 1)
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
        let first = try #require(position(read.sut, read.ship, at: start, anchor: nil))
        let second = try #require(position(read.sut, read.ship, at: end, anchor: nil))
        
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
                first: position(read.sut, read.ship, at: start, anchor: nil),
                second: position(read.sut, read.ship, at: start, anchor: nil)
            )
        }
        let next = read.sut.scoped { position(read.sut, read.ship, at: end, anchor: nil) }
        
        // Then
        let first = try #require(scope.first)
        let second = try #require(scope.second)
        let later = try #require(next)
        let withAnchor = agreement(end, later.node, read.anchored.node, read.anchored.position)
        #expect(first.node == second.node)
        #expect(described(later.agreement) == described(TimeConstraint.always.and(withAnchor)))
    }
    
    @Test("a value of located is one node for each place and instant, and a scope's own are dropped after it")
    func valuesOnce() throws {
        // Given
        let read = try reading()
        let (start, end) = (read.table.node(.event("ev_a", .start)), read.table.node(.event("ev_a", .end)))
        func value(at place: String, when node: Int) -> Int {
            read.sut.value(ofLocated: "mira", stage: nil, at: place, when: node, in: nil)
        }
        
        // When
        let first = value(at: "pl_ship", when: start)
        let scope = read.sut.scoped {
            (first: value(at: "pl_ship", when: start), made: value(at: "pl_ship", when: end))
        }
        let others = [value(at: "pl_harbor", when: start), value(at: "pl_ship", when: end)]
        
        // Then
        #expect(scope.first == first)
        #expect(value(at: "pl_ship", when: start) == first)
        #expect(Set(others + [first, scope.made]).count == 4)
    }
    
    @Test("a place no location effect moves has no position in the book, and a person has one")
    func readsNoneOfFixedPlaces() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        let harbor = StageKey(entity: "pl_harbor", start: nil)
        let mira = StageKey(entity: "mira", start: nil)
        
        // When
        let fixed = position(read.sut, harbor, at: node, anchor: nil)
        let person = position(read.sut, mira, at: node, anchor: nil)
        
        // Then
        #expect(fixed == nil)
        #expect(person != nil)
    }
    
    @Test("the records' positions agree with those before them, as a position read later does")
    func agreesAmongRecords() throws {
        // Given
        let read = try reading(Self.records + [Self.atStart])
        let points: [TimePoint] = [.event("ev_a", .start), .event("ev_b", .end)].sorted { point, other in
            read.choices.position(of: read.ship, at: point) < read.choices.position(of: read.ship, at: other)
        }
        
        // When
        let first = try #require(position(read.sut, read.ship, at: read.table.node(points[0]), anchor: points[0]))
        let second = try #require(position(read.sut, read.ship, at: read.table.node(points[1]), anchor: points[1]))
        
        // Then
        let withFirst = agreement(read.table.node(points[1]), second.node, read.table.node(points[0]), first.node)
        #expect(first.node == read.choices.position(of: read.ship, at: points[0]))
        #expect(described(first.agreement) == described(.always))
        #expect(described(second.agreement) == described(TimeConstraint.always.and(withFirst)))
    }
    
    @Test("a rule binds the positions read after it in the search that reads it, and the records' read before it")
    func bindsLaterPositions() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        
        // When
        let bound = read.sut.scoped {
            let binding = read.sut.binding(read.ship, in: nil, by: inFirstPlace)
            
            return (binding: binding, later: position(read.sut, read.ship, at: node, anchor: nil))
        }
        
        // Then
        let later = try #require(bound.later)
        let elsewhere = ChoiceTable.position(later.node, in: 1...1, isNegated: true)
        let anchoredElsewhere = ChoiceTable.position(read.anchored.position, in: 1...1, isNegated: true)
        #expect(outcome(read.table, bound.binding + [later.agreement, elsewhere]) == .empty)
        #expect(outcome(read.table, bound.binding + [anchoredElsewhere]) == .empty)
        #expect(outcome(read.table, [later.agreement, elsewhere]) == .found)
    }
    
    @Test("a rule's definitions lie beside the agreement of a position read after it, never under its disjunction")
    func keepsRuleDefinitionsApart() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        
        // When
        let bound = read.sut.scoped {
            let binding = read.sut.binding(read.ship, in: nil, by: Self.defining(read.table))
            let later = read.sut.position(
                of: read.ship,
                at: node,
                anchor: nil,
                in: nil,
                allowing: Self.anywhere
            )
            
            return (binding: binding, later: later)
        }
        
        // Then
        let later = try #require(bound.later)
        let elsewhere = ChoiceTable.position(later.position, in: 1...1, isNegated: true)
        #expect(bound.binding.map(\.defined.isEmpty) == [true, false])
        #expect(later.agreement.constraint.defined.isEmpty)
        #expect(later.agreement.definitions.map(\.defined.count) == [1])
        #expect(outcome(read.table, bound.binding + later.agreement.constraints + [elsewhere]) == .empty)
        #expect(outcome(read.table, later.agreement.constraints + [elsewhere]) == .found)
    }
    
    @Test("a rule binds no position in another search, nor in the next scope")
    func bindsNoOtherSearch() throws {
        // Given
        let read = try reading()
        let start = read.table.node(.event("ev_a", .start))
        let end = read.table.node(.event("ev_a", .end))
        
        // When
        let other = read.sut.scoped {
            _ = read.sut.binding(read.ship, in: nil, by: inFirstPlace)
            
            return position(read.sut, read.ship, at: start, anchor: nil)
        }
        let next = read.sut.scoped { position(read.sut, read.ship, at: end, anchor: nil) }
        
        // Then
        let found = try #require(other)
        let later = try #require(next)
        let elsewhere = ChoiceTable.position(found.node, in: 1...1, isNegated: true)
        let withAnchor = agreement(end, later.node, read.anchored.node, read.anchored.position)
        #expect(outcome(read.table, [found.agreement, elsewhere]) == .found)
        #expect(described(later.agreement) == described(TimeConstraint.always.and(withAnchor)))
    }
    
    @Test("a position the book makes lies where `allowing` puts it apart from its agreement, read again too")
    func allowsMadePosition() throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        let point = TimePoint.event("ev_b", .end)
        
        // When
        let made = try #require(position(read.sut, read.ship, at: node, anchor: nil, allowing: Self.inSecondPlace))
        let again = try #require(position(read.sut, read.ship, at: node, anchor: nil, allowing: Self.inSecondPlace))
        let anchored = try #require(position(read.sut, read.ship, at: read.anchored.node, anchor: point))
        
        // Then
        let withAnchor = agreement(node, made.node, read.anchored.node, read.anchored.position)
        #expect(described(made.agreement) == described(TimeConstraint.always.and(withAnchor)))
        #expect(described(made.allowed) == described(Self.inSecondPlace(made.node, node)))
        #expect(described(again.agreement) == described(made.agreement))
        #expect(described(again.allowed) == described(made.allowed))
        #expect(described(anchored.agreement) == described(.always))
        #expect(described(anchored.allowed) == described(.always))
    }
    
    @Test("a reading's notes are where each position the book makes at an anchor lies, and no other's", arguments: [
        false,
        true
    ])
    func notesMadeAnchors(isMadeBefore: Bool) throws {
        // Given
        let read = try reading()
        let node = read.table.node(.event("ev_a", .start))
        let point = TimePoint.event("ev_a", .start)
        if isMadeBefore {
            _ = position(read.sut, read.ship, at: node, anchor: point, allowing: Self.inSecondPlace)
        }
        
        // When
        let noted = read.sut.noting {
            [
                position(read.sut, read.ship, at: node, anchor: point, allowing: Self.inSecondPlace),
                position(read.sut, read.ship, at: node, anchor: point, allowing: Self.inSecondPlace),
                position(read.sut, read.ship, at: read.table.makeNode(), anchor: nil, allowing: Self.inSecondPlace),
                position(read.sut, read.ship, at: read.anchored.node, anchor: .event("ev_b", .end))
            ]
        }
        
        // Then
        let made = try #require(noted.result[0])
        #expect(noted.allowed.map(described) == [described(Self.inSecondPlace(made.node, node))])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// That a position may lie anywhere, which the tests but one read as `allowing`.
    private static func anywhere(_ position: Int, _ node: Int) -> TimeConstraint {
        .always
    }
    
    /// That the position is the place numbered 2, at any instant.
    private static func inSecondPlace(_ position: Int, _ node: Int) -> TimeConstraint {
        ChoiceTable.position(position, in: 2...2, isNegated: false)
    }
    
    /// That the position is the place numbered 1 where a truth node of its own is true, which a definition beside it
    /// stands for, wherever the rule binds it.
    private static func defining(_ table: PointTable) -> PositionRule {
        PositionRule { _, _, position in
            let node = table.makeNode()
            let definition = TimeConstraint(
                formula: .any([
                    ChoiceTable.truth(of: node, isNegated: true).formula,
                    ChoiceTable.position(position, in: 1...1, isNegated: false).formula
                ]),
                defined: [node]
            )
            
            return DefinitionalForm(ChoiceTable.truth(of: node, isNegated: false), definitions: [definition])
        }
    }
    
    /// A book over the records' choices, the ship's one stage, and its position the records read at the end of `ev_b`.
    private func reading(_ records: [String] = Self.records) throws -> (
        sut: PositionBook,
        ship: StageKey,
        table: PointTable,
        choices: ChoiceTable,
        anchored: (node: Int, position: Int)
    ) {
        let canon = try fixture.canon(records)
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let containment = PlaceContainment(canon: canon)
        let choices = ChoiceTable(canon: canon, map: map, table: table, movers: containment.free)
        let ship = try #require(map.stages(meant: "pl_ship", stage: nil, at: nil).first)
        let sut = PositionBook(choices: choices, table: table, containment: containment)
        let anchor = TimePoint.event("ev_b", .end)
        let anchored = (node: table.node(anchor), position: choices.position(of: ship, at: anchor))
        
        return (sut: sut, ship: ship, table: table, choices: choices, anchored: anchored)
    }
    
    /// The position the book reads, one it makes lying where `allowing` puts it.
    private func position(
        _ book: PositionBook,
        _ key: StageKey,
        at node: Int,
        anchor: TimePoint?,
        allowing: (Int, Int) -> TimeConstraint = Self.anywhere
    ) -> (node: Int, agreement: TimeConstraint, allowed: TimeConstraint)? {
        book.position(of: key, at: node, anchor: anchor, in: nil, allowing: allowing)
            .map { (node: $0.position, agreement: $0.agreement.constraint, allowed: $0.allowed) }
    }
    
    /// What a search of `constraints` alone finds.
    private func outcome(_ table: PointTable, _ constraints: [TimeConstraint]) -> SearchOutcome {
        TimeNetwork(nodeCount: table.count, constraints: constraints).outcome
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
