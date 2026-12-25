//
//  TellingOrderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which tellings of a world have a rank, those that may lie in a ring in each branch their event holds in, and which
/// rest on one instant with the others of their teller.
@Suite("Telling Order Tests")
struct TellingOrderTests {
    // MARK: - Property
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("two who tell each other have ranks of their own, and one they pass it on to has none")
    func ranksRing() throws {
        // Given
        let canon = try canon([
            told("ev_tell", #"{"kind": "learns", "entity": "ann", "of": "ev_fall", "from": "bob"}"#),
            told("ev_answer", #"{"kind": "learns", "entity": "bob", "of": "ev_fall", "from": "ann"}"#),
            told("ev_pass", #"{"kind": "learns", "entity": "cat", "of": "ev_fall", "from": "ann"}"#)
        ])
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let count = table.count
        
        // When
        let sut = TellingOrder(canon: canon, map: map, table: table)
        
        // Then
        let ranks = ["ev_tell", "ev_answer"].compactMap { sut.rank(of: $0, effect: 0, in: nil) }
        #expect(Set(ranks.map(\.node)).count == 2)
        #expect(Set(ranks.compactMap(\.support?.stage.entity)) == ["ann", "bob"])
        #expect(sut.rank(of: "ev_pass", effect: 0, in: nil) == nil)
        #expect(table.count == count + 6)
    }
    
    @Test("tellings of different things, an explained one and one of an event selector close no ring")
    func leavesOthers() throws {
        // Given
        let canon = try canon([
            told("ev_tell", #"{"kind": "learns", "entity": "ann", "of": "ev_fall", "from": "bob"}"#),
            told("ev_other", #"{"kind": "learns", "entity": "bob", "of": "ev_tell", "from": "ann"}"#),
            told("ev_seen", #"{"kind": "learns", "entity": "bob", "of": "ev_fall", "from": "ann", "way": "a vision"}"#),
            told("ev_all", #"{"kind": "learns", "entity": "bob", "of": {"entity": "cat"}, "from": "ann"}"#)
        ])
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let count = table.count
        
        // When
        let sut = TellingOrder(canon: canon, map: map, table: table)
        
        // Then
        #expect(sut.rank(of: "ev_tell", effect: 0, in: nil) == nil)
        #expect(table.count == count)
    }
    
    @Test("one who tells a self of theirs has a rank in each branch the event holds in, equal propositions as one")
    func ranksInBranches() throws {
        // Given
        let who = #"{"did": {"entity": "cat", "event": "ev_fall"}}"#
        let same = #"{"did": {"event": "ev_fall", "entity": "cat"}}"#
        let canon = try canon([
            #"{"type": "branch", "id": "br_one", "summary": "s"}"#,
            #"{"type": "branch", "id": "br_two", "summary": "s"}"#,
            told("ev_self", #"{"kind": "learns", "entity": "ann", "that": \#(who), "from": "ann"}"#),
            TimeFixture.event("ev_tell", #""branches": ["br_one"], "effects": ["#
                + #"{"kind": "learns", "entity": "bob", "that": \#(same), "from": "ann"}, "#
                + #"{"kind": "learns", "entity": "ann", "that": \#(who), "from": "bob"}]"#)
        ])
        
        let table = PointTable()
        
        // When
        let sut = TellingOrder(canon: canon, map: StageMap(canon: canon, table: table), table: table)
        
        // Then
        let one = [("ev_self", 0), ("ev_tell", 0), ("ev_tell", 1)].compactMap {
            sut.rank(of: $0.0, effect: $0.1, in: "br_one")?.node
        }
        #expect(Set(one).count == 3)
        #expect(sut.rank(of: "ev_self", effect: 0, in: "br_two") != nil)
        #expect(sut.rank(of: "ev_tell", effect: 0, in: "br_two") == nil)
    }
    
    @Test("all a teller tells rests on one instant, and each telling on its own where one of them has two stages")
    func sharesSupport() throws {
        // Given
        let tellings = [
            told("ev_first", #"{"kind": "learns", "entity": "bob", "of": "ev_fall", "from": "ann"}"#),
            told("ev_second", #"{"kind": "learns", "entity": "bob", "of": "ev_fall", "from": "ann"}"#),
            told("ev_answer", #"{"kind": "learns", "entity": "ann", "of": "ev_fall", "from": "bob"}"#)
        ]
        let steady = try canon(tellings)
        let travelled = try canon(tellings + [
            told("ev_leave", #"{"kind": "exists", "entity": "bob", "ends": true}"#),
            told("ev_return", #"{"kind": "exists", "entity": "bob", "from": "ev_leave"}"#)
        ])
        
        // When
        let ranks = [steady, travelled].map { canon in
            let table = PointTable()
            let sut = TellingOrder(canon: canon, map: StageMap(canon: canon, table: table), table: table)
            
            return ["ev_first", "ev_second", "ev_answer"].compactMap { sut.rank(of: $0, effect: 0, in: nil) }
        }
        
        // Then
        #expect(ranks.map(\.count) == [3, 3])
        #expect(ranks[0][0].support?.instant == ranks[0][1].support?.instant)
        #expect(ranks[0][0].support?.instant != ranks[0][2].support?.instant)
        #expect(ranks[1].compactMap(\.support?.instant).isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The records with ann, bob, cat and an event `ev_fall` that cat takes part in.
    private func canon(_ records: [String]) throws -> Canon {
        let people = ["ann", "bob", "cat"].map { #"{"type": "entity", "id": "\#($0)", "kind": "person"}"# }
        let fall = TimeFixture.event("ev_fall", #""participants": [{"entity": "cat"}]"#)
        
        return try fixture.canon([TimeFixture.calendar] + people + [fall] + records)
    }
    
    private func told(_ id: String, _ effect: String) -> String {
        TimeFixture.event(id, #""effects": [\#(effect)]"#)
    }
}
