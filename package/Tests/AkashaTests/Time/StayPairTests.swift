//
//  StayPairTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What two stays of a ship that stays where it was put until it is moved have between them.
@Suite("Stay Pair Tests")
struct StayPairTests {
    // MARK: - Property
    /// The ship is put in the harbor on day 1 and moved to the isle from day 3 in two days, by sail.
    private static let voyage = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "harbor", "kind": "place"}"#,
        #"{"type": "entity", "id": "isle", "kind": "place"}"#,
        #"{"type": "entity", "id": "ship", "kind": "place"}"#,
        TimeFixture.event(
            "ev_a",
            #"\#(TimeFixture.day(1)), "effects": [{"kind": "location", "entity": "ship", "place": "harbor"}]"#
        ),
        TimeFixture.event(
            "ev_b",
            #"\#(TimeFixture.day(3)), "duration": {"day": 2}, "#
                + #""effects": [{"kind": "location", "entity": "ship", "place": "isle", "means": "sail"}]"#
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a stay that ends in no history has no time after it, so the time between is bounded by the other's end")
    func boundsTimeByStaysThatEnd() throws {
        // Given
        let history = try TimePhase(canon: try fixture.canon(Self.voyage)).history()
        let sut = try #require(history.pairs(of: StageKey(entity: "ship", start: nil)).first { pair in
            pair.stays.first.event != nil && pair.stays.second.event != nil
        })
        
        // When
        let gap = sut.gap(in: history)
        let means = sut.means(in: history)
        
        // Then
        #expect(gap == Bound(72, isStrict: true))
        #expect(means == [CodePointString("sail")])
    }
    
    // MARK: - Public
    // MARK: - Private
}
