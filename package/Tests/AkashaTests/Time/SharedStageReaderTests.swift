//
//  SharedStageReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Propositions over windows in which two stages of an entity share instants, each read in the one stage a history
/// means at each instant.
@Suite("Shared Stage Reader Tests")
struct SharedStageReaderTests {
    // MARK: - Property
    /// Mira is born on day 1, and departs on day 20 to arrive on day 10, so that two of her stages hold days 10 to 20.
    /// She is at the harbor on day 5, where she learns of the bell and turns angry. On day 12 the second of the two
    /// learns of the lamp and turns calm.
    private static let world = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mira", "kind": "person"}"#,
        #"{"type": "entity", "id": "pl_harbor", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_tower", "kind": "place"}"#,
        event("ev_born", day: 1, #""effects": [{"kind": "exists", "entity": "mira"}]"#),
        event(
            "ev_go",
            day: 20,
            #""effects": [{"kind": "exists", "entity": "mira", "ends": true, "stage": "ev_born"}]"#
        ),
        event("ev_come", day: 10, #""effects": [{"kind": "exists", "entity": "mira", "from": "ev_go"}]"#),
        event(
            "ev_lamp",
            day: 12,
            #""participants": [{"entity": "mira", "stage": "ev_come"}], "effects": [\#(calm)]"#
        ),
        event("ev_noon", day: 15, #""participants": []"#),
        event("ev_late", day: 28, #""participants": []"#),
        event("ev_bell", day: 5, #""place": "pl_harbor", "participants": [{"entity": "mira"}], "effects": [\#(anger)]"#)
    ]
    private static let anger = #"{"kind": "attribute", "entity": "mira", "key": "mood", "value": "angry"}"#
    private static let calm =
        #"{"kind": "attribute", "entity": "mira", "stage": "ev_come", "key": "mood", "value": "calm"}"#
    /// An hour the first of the two lives through day 8.
    private static let nap = event(
        "ev_nap",
        day: 8,
        #""participants": [{"entity": "mira", "stage": "ev_born", "lived": {"hour": 1}}]"#
    )
    /// From after her birth to day 28, days 10 to 20 among it.
    private static let whole = #"[{"after": "ev_born"}, {"before": "ev_late"}]"#
    private static let noon = #"{"event": "ev_noon", "point": "start"}"#
    /// Days in which both stages hold every instant.
    private static let shared = #"{"at": {"year": 1, "month": 1, "day": 15}}"#
    private static let isolated = #"{"at": {"year": 1, "month": 1, "day": 5}}"#
    
    /// Each statement, or none, with a proposition over a window and its truth across the histories.
    private static let readings: [(statements: [String], proposition: String, truth: Truth)] = [
        // One stage alone holds day 5, so what holds in it then holds at some instant of a longer window.
        ([], located("pl_harbor", whole), .true),
        ([], angry(whole), .true),
        ([], knows("ev_bell", whole), .true),
        ([], age(0, whole), .true),
        ([], located("pl_harbor", isolated), .true),
        // At each instant of day 15 either stage may be the one meant, of 14 days or of 24.
        ([], age(0, shared), .true),
        ([], located("pl_tower", shared), .open),
        // What fails over a window fails at each instant read in it, whoever is meant there.
        ([], knows("ev_lamp", shared), .open),
        ([not(knows("ev_lamp", shared))], knows("ev_lamp", noon), .false),
        // She is the one who does not know throughout the day, so she is the angry one.
        ([not(knows("ev_lamp", shared))], angry(noon), .true),
        ([not(angry(shared))], knows("ev_lamp", shared), .true),
        ([not(angry(shared))], knows("ev_lamp", noon), .true),
        ([not(located("pl_tower", whole))], located("pl_tower", noon), .false),
        ([not(located("pl_tower", shared))], located("pl_tower", shared), .false)
    ]
    
    /// The nights and the mornings after noon of day 15 in which both stages hold every instant.
    private static let nights = #"[{"after": "ev_noon"}, {"before": "ev_go"}, {"part": "night"}]"#
    private static let mornings = #"[{"after": "ev_noon"}, {"before": "ev_go"}, {"part": "morning"}]"#
    /// A proposition over each kind of window with its truth where she knows of the lamp at no night and is angry in no
    /// morning, so that the first of the two is meant at every night and the second in every morning.
    private static let inTurn: [(proposition: String, truth: Truth)] = [
        (angry(nights), .true),
        (knows("ev_lamp", nights), .false),
        (angry(mornings), .false),
        (knows("ev_lamp", mornings), .true),
        (angry(#"[{"after": "ev_noon"}, {"before": "ev_go"}]"#), .true)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a proposition over a window reads one stage at each instant", arguments: readings.indices, [false, true])
    func readsOneStageAtEachInstant(index: Int, hasNap: Bool) throws {
        // Given
        let (statements, proposition, truth) = Self.readings[index]
        let sut = try phase(statements, adding: hasNap ? [Self.nap] : []).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("two propositions that fail over one window in turn rule out each stage, and leave no history")
    func rulesOutEachStageTogether() throws {
        // Given
        let statements = [Self.not(Self.angry(Self.shared)), Self.not(Self.knows("ev_lamp", Self.shared))]
        let sut = try statements.map { try phase([$0]) } + [phase(statements)]
        
        // When
        let hasHistory = sut.map { (try? $0.history()) != nil }
        
        // Then
        #expect(hasHistory == [true, true, false])
    }
    
    @Test("propositions that fail over windows repeating apart each rule at their own instants", arguments: inTurn)
    func readsRepeatingWindowsTogether(proposition: String, truth: Truth) throws {
        // Given
        let statements = [Self.not(Self.knows("ev_lamp", Self.nights)), Self.not(Self.angry(Self.mornings))]
        let sut = try phase(statements).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func event(_ id: String, day: Int, _ fields: String) -> String {
        TimeFixture.event(id, #"\#(TimeFixture.day(day)), \#(fields)"#)
    }
    
    private static func located(_ place: String, _ at: String) -> String {
        #"{"located": {"entity": "mira", "place": "\#(place)", "at": \#(at)}}"#
    }
    
    private static func angry(_ at: String) -> String {
        #"{"fluent": \#(anger), "at": \#(at)}"#
    }
    
    private static func knows(_ event: String, _ at: String) -> String {
        #"{"knows": {"entity": "mira", "event": "\#(event)", "at": \#(at)}}"#
    }
    
    private static func age(_ value: Int, _ at: String) -> String {
        #"{"age": {"entity": "mira", "value": \#(value), "at": \#(at)}}"#
    }
    
    private static func not(_ proposition: String) -> String {
        #"{"not": \#(proposition)}"#
    }
    
    /// The world with a statement of each of `statements`, and `records`.
    private func phase(_ statements: [String], adding records: [String] = []) throws -> TimePhase {
        let stated = statements.enumerated().map { TimeFixture.statement("st_\($0.offset)", $0.element) }
        
        return TimePhase(canon: try fixture.canon(Self.world + records + stated))
    }
}
