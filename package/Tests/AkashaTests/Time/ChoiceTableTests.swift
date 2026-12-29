//
//  ChoiceTableTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// In which branches a record gives a position or a presence a node, and which of the choices the records read bear on
/// a branch.
@Suite("Choice Table Tests")
struct ChoiceTableTests {
    // MARK: - Property
    /// Ann leaves `br_a` for `br_b`, a feast in both branches at which others were, and Bob.
    private static let records = [
        TimeFixture.calendar,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        #"{"type": "entity", "id": "pl_hall", "kind": "place"}"#,
        #"{"type": "entity", "id": "ann", "kind": "person"}"#,
        #"{"type": "entity", "id": "bob", "kind": "person"}"#,
        TimeFixture.event("ev_feast", #"\#(TimeFixture.day(1)), "others": true"#),
        TimeFixture.event("ev_leaves", """
            \(TimeFixture.day(2)), "branches": ["br_a"], \
            "effects": [{"kind": "exists", "entity": "ann", "ends": true}]
            """),
        TimeFixture.event("ev_arrives", """
            \(TimeFixture.day(3)), "branches": ["br_b"], \
            "effects": [{"kind": "exists", "entity": "ann", "from": "ev_leaves"}]
            """)
    ]
    
    /// A record of `br_b` that holds where Bob was at the feast, and the branches it is read in.
    private static let readings: [(record: String, branches: [String])] = [
        (statement(bobInHall), ["br_b"]),
        (statement(#"{"in": "br_a", "holds": \#(bobInHall)}"#), ["br_a"]),
        (statement(#"{"knows": {"entity": "bob", "that": \#(bobInHall), "at": "ev_feast"}}"#), ["br_b"]),
        (statement(#"{"knows": {"entity": "ann", "that": \#(bobInHall), "at": "ev_arrives"}}"#), ["br_a", "br_b"]),
        (learning(#""entity": "ann""#), ["br_b"]),
        (learning(#""entity": "bob", "from": "ann""#), ["br_a", "br_b"]),
        (using("bob"), ["br_b"]),
        (using("ann"), ["br_a", "br_b"])
    ]
    
    private static let bobInHall = #"{"located": {"entity": "bob", "place": "pl_hall", "at": "ev_feast"}}"#
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a position at an anchor has a node in the branches a record reads it in alone", arguments: Self.readings)
    func makesPositionsWhereRead(record: String, branches: [String]) throws {
        // Given
        let sut = try choices(Self.records + [record])
        
        // When
        let read = ["br_a", "br_b"].filter { branch in
            !sut.reading(in: branch).anchors(of: StageKey(entity: "bob", start: nil)).isEmpty
        }
        
        // Then
        #expect(read == branches)
    }
    
    @Test("whether a stage took part bears on every branch of the event, as read in it, and its presence on its own")
    func readsTakingPartInEachBranch() throws {
        // Given
        let bob = StageKey(entity: "bob", start: nil)
        let sut = try choices(Self.records + [
            Self.statement(#"{"did": {"entity": "bob", "event": "ev_feast"}}"#)
        ])
        
        // When
        sut.recording { sut.reading(in: "br_b").note(presenceOf: bob, at: "ev_feast") }
        
        // Then
        #expect(sut.reading(in: "br_a").choices.map(\.branch) == ["br_a"])
        #expect(sut.reading(in: "br_b").choices.map(\.branch) == ["br_b", "br_b"])
    }
    
    @Test("a taking part read in a branch of the event has a presence in each, and none for an event not in it")
    func makesPresencesInEachBranchOfTheEvent() throws {
        // Given
        let bob = StageKey(entity: "bob", start: nil)
        let sut = try choices(Self.records + [
            Self.statement(#"{"not": {"did": {"entity": "bob", "event": "ev_feast"}}}"#),
            TimeFixture.event("ev_wake", #"\#(TimeFixture.day(1)), "others": true, "branches": ["br_a"]"#),
            Self.statement(#"{"not": {"did": {"entity": "bob", "event": "ev_wake"}}}"#, id: "st_wake")
        ])
        
        // When
        let events = ["br_a", "br_b"].map { sut.reading(in: $0).presences(of: bob).map(\.event) }
        
        // Then
        #expect(events == [["ev_feast"], ["ev_feast"]])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A statement of `br_b`.
    private static func statement(_ holds: String, id: String = "st") -> String {
        #"{"type": "statement", "id": "\#(id)", "branches": ["br_b"], "holds": \#(holds)}"#
    }
    
    /// An event of `br_b` in which one learns where Bob was.
    private static func learning(_ fields: String) -> String {
        TimeFixture.event("ev_told", """
            \(TimeFixture.day(4)), "branches": ["br_b"], \
            "effects": [{"kind": "learns", \(fields), "that": \(bobInHall)}]
            """)
    }
    
    /// An event of `br_b` in which the entity acts on where Bob was.
    private static func using(_ entity: String) -> String {
        TimeFixture.event("ev_acts", """
            \(TimeFixture.day(4)), "branches": ["br_b"], \
            "uses": [{"entity": "\(entity)", "that": \(bobInHall)}]
            """)
    }
    
    private func choices(_ records: [String]) throws -> ChoiceTable {
        let canon = try fixture.canon(records)
        let table = PointTable()
        
        return ChoiceTable(canon: canon, map: StageMap(canon: canon, table: table), table: table)
    }
}
