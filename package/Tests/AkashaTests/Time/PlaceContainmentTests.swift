//
//  PlaceContainmentTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What contains what, and which places a free mover's position may hold.
@Suite("Place Containment Tests")
struct PlaceContainmentTests {
    // MARK: - Property
    /// A ship a voyage moves, with a cabin in it; a raft that only takes part in an event at the dock, which lies in
    /// the ship, with a crate in the raft; and a barge that only takes part in an event at the quay, with a sack in it.
    private static let harbour = [
        TimeFixture.calendar,
        place("sea", within: nil),
        place("quay", within: nil),
        place("ship", within: "sea"),
        place("cabin", within: "ship"),
        place("dock", within: "ship"),
        place("raft", within: "sea"),
        place("crate", within: "raft"),
        place("barge", within: "quay"),
        place("sack", within: "barge"),
        TimeFixture.event(
            "ev_voyage",
            #"\#(TimeFixture.day(2)), "effects": [{"kind": "location", "entity": "ship", "place": "quay"}]"#
        ),
        TimeFixture.event(
            "ev_mooring",
            #"\#(TimeFixture.day(3)), "place": "dock", "participants": [{"entity": "raft"}]"#
        ),
        TimeFixture.event(
            "ev_loading",
            #"\#(TimeFixture.day(4)), "place": "quay", "participants": [{"entity": "barge"}]"#
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a place a free mover may hold is one on whose chain it lies, or past a mover there, at one of its stays")
    func findsPlacesFreeMoversMayHold() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.harbour))
        
        // When
        let held = ["ship", "cabin", "crate", "sack", "quay", "sea"].filter { sut.mayMoveFreely($0) }
        
        // Then
        #expect(held == ["ship", "cabin", "crate"])
    }
    
    @Test("in a world with no free mover no place may be held by one")
    func findsNoneWithoutFreeMovers() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Array(Self.harbour.prefix(10))))
        
        // When
        let held = ["ship", "cabin", "crate", "sack"].filter { sut.mayMoveFreely($0) }
        
        // Then
        #expect(held.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
}
