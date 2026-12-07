//
//  StageWindowTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// A proposition whose `at` is a window, read on its failing side: false at every instant the window allows, solved by
/// the time phase and read across its histories.
@Suite("Stage Window Tests")
struct StageWindowTests {
    // MARK: - Property
    /// Kael is calm until a record changes his mood; the window opens with `ev_open` in year 3.
    private static let people = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person", "attributes": {"mood": "calm"}}"#,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        #"{"type": "entity", "id": "osric", "kind": "person"}"#,
        #"{"type": "entity", "id": "ida", "kind": "person"}"#,
        #"{"type": "entity", "id": "town", "kind": "place"}"#,
        #"{"type": "entity", "id": "inn", "kind": "place", "within": "town"}"#,
        #"{"type": "entity", "id": "keep", "kind": "place"}"#,
        event("ev_open", TimeFixture.year(3)),
        event("ev_poison", #"\#(TimeFixture.year(1)), "participants": [{"entity": "osric"}]"#)
    ]
    /// At night, in any day: not one interval.
    private static let nights = #"{"part": "night"}"#
    
    /// A proposition over a window and its truth across the histories.
    private static let readings: [([String], String, Truth)] = [
        // Failing at every night is not read, so no history is known where it holds; Kael is angry every night after
        // year 4 in every history.
        (people + [angering("ev_anger", year: 4)], #"{"not": \#(fluent("angry", at: nights))}"#, .undecided)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a negated window whose instants are not one interval rules out no history")
    func acceptsNights() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.people + [
            Self.angering("ev_anger", year: 4),
            Self.statement("st", #"{"not": \#(Self.fluent("angry", at: Self.nights))}"#)
        ]))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a proposition over a window the implementation does not read is undecided", arguments: readings)
    func readsTruth(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func event(_ id: String, _ fields: String) -> String {
        TimeFixture.event(id, fields)
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        TimeFixture.statement(id, proposition)
    }
    
    private static func mood(_ entity: String, _ value: String) -> String {
        #"{"kind": "attribute", "entity": "\#(entity)", "key": "mood", "value": "\#(value)"}"#
    }
    
    /// An event in `year` that makes Kael angry.
    private static func angering(_ id: String, year: Int) -> String {
        event(id, #"\#(TimeFixture.year(year)), "effects": [\#(mood("kael", "angry"))]"#)
    }
    
    private static func fluent(_ value: String, at moment: String) -> String {
        #"{"fluent": {"kind": "attribute", "entity": "kael", "key": "mood", "value": "\#(value)"}, "at": \#(moment)}"#
    }
}
