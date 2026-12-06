//
//  SupervaluationTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The truth of propositions across the histories the records allow.
@Suite("Supervaluation Tests")
struct SupervaluationTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    private static let saysX = #"{"kind": "says", "entity": "mara", "that": {"text": "x"}}"#
    /// Events on days 1, 3 and 5, Mara born on day 3 and saying x on days 1 and 5, and an event of no time.
    private static let days = [
        TimeFixture.calendar,
        mara,
        #"{"type": "branch", "id": "br"}"#,
        TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(saysX)]"#),
        TimeFixture.event("ev_b", #"\#(TimeFixture.day(3)), "effects": [\#(born)]"#),
        TimeFixture.event("ev_c", #"\#(TimeFixture.day(5)), "effects": [\#(saysX)]"#),
        TimeFixture.event("ev_free", "")
    ]
    /// Mara is born at hour 0 of year 1 and leaves `br_a` at hour 0 of year 31, arriving in `br_b` at hour 0 of year 5,
    /// as old as she left. Events of no participant lie at hour 12 of years 7 and 40.
    private static let crossing = [
        TimeFixture.calendar,
        mara,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        TimeFixture.event("ev_arrive", #"""
            "time": {"at": {"year": 5, "month": 1, "day": 1, "hour": 0}}, "branches": ["br_b"],
            "effects": [{"kind": "exists", "entity": "mara", "from": "ev_depart"}]
            """#),
        TimeFixture.event("ev_birth", #"""
            "time": {"at": {"year": 1, "month": 1, "day": 1, "hour": 0}}, "effects": [\#(born)]
            """#),
        TimeFixture.event("ev_depart", #"""
            "time": {"at": {"year": 31, "month": 1, "day": 1, "hour": 0}}, "branches": ["br_a"],
            "effects": [{"kind": "exists", "entity": "mara", "ends": true}]
            """#),
        TimeFixture.event("ev_q", #""time": {"at": {"year": 7, "month": 1, "day": 1, "hour": 12}}"#),
        TimeFixture.event("ev_x", #""time": {"at": {"year": 40, "month": 1, "day": 1, "hour": 12}}"#)
    ]
    /// Kai is born in year 1. In the first loop he and Ana fall in year 12 and he dies in year 15; in the second he
    /// wakes in year 11 from that death.
    private static let loops = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "ana", "kind": "person"}"#,
        #"{"type": "entity", "id": "kai", "kind": "person"}"#,
        #"{"type": "branch", "id": "l1"}"#,
        #"{"type": "branch", "id": "l2"}"#,
        TimeFixture.event("ev_birth", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "kai"}]"#),
        TimeFixture.event("ev_die", #"""
            \#(TimeFixture.year(15)), "branches": ["l1"], "effects": [{"kind": "exists", "entity": "kai", "ends": true}]
            """#),
        TimeFixture.event("ev_fall", #"""
            \#(TimeFixture.year(12)), "branches": ["l1"], "participants": [{"entity": "kai"}, {"entity": "ana"}]
            """#),
        TimeFixture.event("ev_late", #""time": {"at": {"year": 13, "month": 1, "day": 1, "hour": 12}}"#),
        TimeFixture.event("ev_wake", #"""
            \#(TimeFixture.year(11)), "branches": ["l2"],
            "effects": [{"kind": "exists", "entity": "kai", "from": "ev_die"}]
            """#)
    ]
    
    /// A world, a proposition read in it, and the truth the implementation gives it.
    private static let readings: [([String], String, Truth)] = [
        // Failing at every instant of a partial date is not read, so no history is known where it holds.
        (days, #"{"not": \#(mood("angry", at: #"{"at": {"month": 1, "day": 4}}"#))}"#, .undecided)
    ]
    
    /// Propositions read in one branch of `crossing` or of `loops`.
    private static let branchReadings: [([String], String, String?, Truth)] = [
        (crossing, #"{"did": {"event": "ev_depart"}}"#, "br_a", .true),
        (crossing, #"{"did": {"event": "ev_depart"}}"#, "br_b", .false),
        (crossing, #"{"not": {"did": {"event": "ev_depart"}}}"#, "br_b", .true),
        (crossing, #"{"in": "br_a", "holds": {"did": {"event": "ev_depart"}}}"#, "br_b", .true),
        (crossing, #"{"in": "br_b", "holds": {"did": {"event": "ev_depart"}}}"#, "br_a", .false),
        // Along her predecessor, read in `br_a`, she is 30 at her arrival and 32 two and a half years later.
        (crossing, age(32, stage: "ev_arrive", at: "ev_q"), "br_b", .true),
        (crossing, age(33, stage: "ev_arrive", at: "ev_q"), "br_b", .false),
        (crossing, age(32, stage: "ev_arrive", at: "ev_q"), "br_a", .false),
        (crossing, age(39, stage: "ev_birth", at: "ev_x"), "br_b", .true),
        (crossing, age(39, stage: "ev_birth", at: "ev_x"), "br_a", .false),
        (crossing, #"{"exists": {"entity": "mara", "at": "ev_x"}}"#, "br_a", .false),
        (crossing, #"{"exists": {"entity": "mara", "at": "ev_x"}}"#, "br_b", .true),
        // The regressor knows in the second loop what he took part in in the first; the girl knows it only there.
        (loops, knows("kai", stage: "ev_wake", event: "ev_fall", at: "ev_late"), "l2", .true),
        (loops, knows("ana", event: "ev_fall", at: "ev_late"), "l1", .true),
        (loops, knows("ana", event: "ev_fall", at: "ev_late"), "l2", .false)
    ]
    
    /// The outcomes of the searches where the proposition holds and where it fails, and the truth they give.
    private static let outcomes: [(SearchOutcome, SearchOutcome, Truth)] = [
        (.found, .empty, .true),
        (.cut, .empty, .true),
        (.empty, .found, .false),
        (.empty, .cut, .false),
        (.found, .found, .open),
        (.found, .cut, .undecided),
        (.cut, .found, .undecided),
        (.cut, .cut, .undecided),
        (.unconfirmed, .empty, .true),
        (.empty, .unconfirmed, .false),
        (.found, .unconfirmed, .undecided),
        (.unconfirmed, .found, .undecided),
        (.empty, .empty, .undecided)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a proposition the implementation does not read in time is undecided", arguments: readings)
    func readsTruth(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a proposition read in one branch is true, false or open across the histories of that branch",
          arguments: branchReadings)
    func readsTruthInBranch(records: [String], proposition: String, branch: String?, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition), in: branch)
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a truth is decided only where a side is left with none or both find a placement",
          arguments: Self.outcomes)
    func combinesOutcomes(holds: SearchOutcome, fails: SearchOutcome, truth: Truth) {
        // Given
        let sut = Truth.self
        
        // When
        let read = sut.init(holds: holds, fails: fails)
        
        // Then
        #expect(read == truth)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func age(_ value: Int, stage: String, at anchor: String) -> String {
        #"{"age": {"entity": "mara", "stage": "\#(stage)", "value": \#(value), "at": "\#(anchor)"}}"#
    }
    
    private static func knows(_ entity: String, event: String, at anchor: String) -> String {
        #"{"knows": {"entity": "\#(entity)", "event": "\#(event)", "at": "\#(anchor)"}}"#
    }
    
    private static func knows(_ entity: String, stage: String, event: String, at anchor: String) -> String {
        #"{"knows": {"entity": "\#(entity)", "stage": "\#(stage)", "event": "\#(event)", "at": "\#(anchor)"}}"#
    }
    
    private static func moodFluent(_ value: String) -> String {
        #"{"attribute": {"entity": "mara", "key": "mood", "value": "\#(value)"}}"#
    }
    
    private static func mood(_ value: String, at moment: String) -> String {
        #"{"fluent": \#(moodFluent(value)), "at": \#(moment)}"#
    }
}
