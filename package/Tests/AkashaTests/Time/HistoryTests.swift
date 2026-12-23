//
//  HistoryTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("History Tests")
struct HistoryTests {
    // MARK: - Property
    /// `ev_b` begins on the day two days after the day `ev_a` begins, the third day of year 1.
    private static let records = [
        TimeFixture.calendar,
        #"{"type": "event", "id": "ev_a", "summary": "s", "time": {"at": {"year": 1, "month": 1, "day": 1}}}"#,
        #"{"type": "event", "id": "ev_b", "summary": "s", "time": {"after": "ev_a", "offset": {"day": 2}}}"#
    ]
    
    /// Mara leaves on day 20 and arrives on day 5, so on day 10 she may be there in either stage, and `ev_c` has her
    /// once.
    private static let traveller = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
        TimeFixture.event(
            "ev_b",
            #"\#(TimeFixture.day(20)), "effects": "#
                + #"[{"kind": "exists", "entity": "mara", "ends": true, "stage": "ev_a"}]"#
        ),
        TimeFixture.event(
            "ev_d",
            #"\#(TimeFixture.day(5)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_b"}]"#
        ),
        TimeFixture.event("ev_c", #"\#(TimeFixture.day(10)), "participants": [{"entity": "mara"}]"#)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a point of no record has no range")
    func readsNoRangeOfAbsentPoint() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.records)).history()
        
        // When
        let absent = sut.range(of: .event("ev_c", .start))
        
        // Then
        #expect(absent == nil)
    }
    
    @Test("a reference means each stage that may hold it, and one stage where a statement names it")
    func readsMeaningsOfReference() throws {
        // Given
        let named = TimeFixture.statement("st_a", #"{"did": {"entity": "mara", "stage": "ev_d", "event": "ev_c"}}"#)
        let sut = try TimePhase(canon: try fixture.canon(Self.traveller)).history()
        let settled = try TimePhase(canon: try fixture.canon(Self.traveller + [named])).history()
        let participant = try #require(fixture.canon(Self.traveller).record("ev_c")?.event?.participants?.first)
        
        // When
        let open = sut.meanings(of: sut.reference(of: participant, at: 0, in: "ev_c")).map(\.key.start)
        let picked = settled.meanings(of: settled.reference(of: participant, at: 0, in: "ev_c")).map(\.key.start)
        
        // Then
        #expect(open == ["ev_a", "ev_d"])
        #expect(picked == ["ev_d"])
    }
    
    @Test("a stage has histories holding an instant only where it may hold it, and the stop it is named for alone")
    func readsStagesHoldingInstants() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.traveller)).history()
        let first = StageKey(entity: "mara", start: "ev_a")
        let later = StageKey(entity: "mara", start: "ev_d")
        let birth = try #require(sut.node(of: .event("ev_a", .start)))
        
        // When
        let held = sut.holding(first, at: birth)
        let unheld = sut.holding(later, at: birth)
        
        // Then
        #expect(held != nil)
        #expect(unheld == nil)
        #expect(sut.mayStop(first, at: "ev_b"))
        #expect(!sut.mayStop(later, at: "ev_b"))
    }
    
    // MARK: - Public
    // MARK: - Private
}
