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
    /// A world, a proposition read in it, and the truth the implementation gives it.
    private static let readings: [([String], String, Truth)] = [
        // Failing at every instant of a partial date is not read, so no history is known where it holds.
        (days, #"{"not": \#(mood("angry", at: #"{"at": {"month": 1, "day": 4}}"#))}"#, .undecided)
    ]
    
    /// The outcomes of the searches where the proposition holds and where it fails, and the truth they give.
    private static let outcomes: [(SearchOutcome, SearchOutcome, Truth)] = [
        (.found, .empty, .true),
        (.stopped, .empty, .true),
        (.empty, .found, .false),
        (.empty, .stopped, .false),
        (.found, .found, .open),
        (.found, .stopped, .undecided),
        (.stopped, .found, .undecided),
        (.stopped, .stopped, .undecided),
        (.unconfirmed, .empty, .true),
        (.empty, .unconfirmed, .false),
        (.found, .unconfirmed, .undecided),
        (.unconfirmed, .found, .undecided),
        (.empty, .empty, .undecided)
    ]
    
    /// A ship a voyage moves, with a cabin in it, at sea, and a quay.
    private static let voyage = [
        TimeFixture.calendar,
        place("sea", within: nil),
        place("quay", within: nil),
        place("ship", within: "sea"),
        place("cabin", within: "ship"),
        TimeFixture.event(
            "ev_voyage",
            #"\#(TimeFixture.day(2)), "effects": [{"kind": "location", "entity": "ship", "place": "quay"}]"#
        )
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
    
    @Test("the places a mover contains are its own tree, itself among them, and a place no event moves has none")
    func readsPlacesMoverContains() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.voyage)).supervaluation()
        
        // When
        let contained = ["ship", "cabin", "sea"].map { mover in
            sut.contained(by: mover).map { run in run.map { sut.places[$0 - 1] } }
        }
        
        // Then
        #expect(contained == [["ship", "cabin"], nil, nil])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func moodFluent(_ value: String) -> String {
        #"{"kind": "attribute", "entity": "mara", "key": "mood", "value": "\#(value)"}"#
    }
    
    private static func mood(_ value: String, at moment: String) -> String {
        #"{"fluent": \#(moodFluent(value)), "at": \#(moment)}"#
    }
    
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
}
