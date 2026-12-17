//
//  LivedStretchTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Personal time over the lived stretches of a stage.
@Suite("Lived Stretch Tests")
struct LivedStretchTests {
    // MARK: - Property
    private static let wood = #"{"type": "entity", "id": "wood", "kind": "person"}"#
    private static let born = TimeFixture.event(
        "ev_birth",
        #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "wood"}]"#
    )
    /// Sixty years in a cave, from the start of year 11 and counted in hours, of which the woodcutter lives two hours.
    private static let cave = TimeFixture.event(
        "ev_cave",
        #"\#(TimeFixture.year(11)), "duration": {"hour": 129600}, "participants": [\#(entry)]"#
    )
    private static let entry = #"{"entity": "wood", "lived": {"hour": 2}}"#
    private static let woodcutter = [
        TimeFixture.calendar,
        wood,
        born,
        cave,
        TimeFixture.event("ev_before", midyear(5)),
        TimeFixture.event("ev_after", midyear(72))
    ]
    /// The woodcutter vanishes in year 80 and comes back from that stop.
    private static let vanish = TimeFixture.event(
        "ev_vanish",
        #"\#(midyear(80)), "effects": [{"kind": "exists", "entity": "wood", "ends": true}]"#
    )
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("ages after a lived stretch grow by the time lived, not by the stretch's length")
    func countsAgesFromPersonalTime() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter)).supervaluation()
        
        // When
        let before = sut.truth(of: try fixture.proposition(age(4, at: #""ev_before""#)))
        let after = sut.truth(of: try fixture.proposition(age(11, at: #""ev_after""#)))
        let stretched = sut.truth(of: try fixture.proposition(age(71, at: #""ev_after""#)))
        
        // Then
        #expect(before == .true)
        #expect(after == .true)
        #expect(stretched == .false)
    }
    
    @Test("personal time across a lived stretch grows by the span the entry lives, not by the stretch's length")
    func livesSpanAcrossStretch() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter)).supervaluation()
        
        // When
        let lived = sut.truth(of: try fixture.proposition(across(#"{"least": {"hour": 1}, "most": {"hour": 5}}"#)))
        let length = sut.truth(of: try fixture.proposition(across(#"{"year": 60}"#)))
        
        // Then
        #expect(lived == .true)
        #expect(length == .false)
    }
    
    @Test("two lived stretches of one stage that overlap refuse at the time phase")
    func refusesOverlappingStretches() throws {
        // Given
        let inner = TimeFixture.event(
            "ev_nap",
            #"\#(TimeFixture.year(20)), "duration": {"year": 1}, "participants": [\#(Self.entry)]"#
        )
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter + [inner]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal != nil)
    }
    
    @Test("a statement that the stretch lasts longer in personal time than its span refuses at the time phase")
    func refusesContradictedSpan() throws {
        // Given
        let statement = TimeFixture.statement("st_lived", across(#"{"year": 60}"#))
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter + [statement]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal != nil)
    }
    
    @Test("a later stage from a stop after a lived stretch continues the stretched personal time")
    func continuesStretchedTime() throws {
        // Given
        let back = TimeFixture.event(
            "ev_back",
            #"\#(TimeFixture.year(200)), "effects": [{"kind": "exists", "entity": "wood", "from": "ev_vanish"}]"#
        )
        let records = Self.woodcutter + [Self.vanish, back, TimeFixture.event("ev_later", Self.midyear(201))]
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let continued = sut.truth(of: try fixture.proposition(age(20, at: #""ev_later""#)))
        let unstretched = sut.truth(of: try fixture.proposition(age(80, at: #""ev_later""#)))
        
        // Then
        #expect(continued == .true)
        #expect(unstretched == .false)
    }
    
    @Test("an entry without a stage that two stages may mean puts the stretch in the stage each history picks")
    func followsPickedStage() throws {
        // Given
        let back = TimeFixture.event(
            "ev_back",
            #"\#(TimeFixture.year(5)), "effects": [{"kind": "exists", "entity": "wood", "from": "ev_vanish"}]"#
        )
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter + [Self.vanish, back])).supervaluation()
        
        // When
        let first = sut.truth(of: try fixture.proposition(age(19, at: #""ev_vanish""#, stage: "ev_birth")))
        let second = sut.truth(of: try fixture.proposition(age(79, at: #""ev_vanish""#, stage: "ev_birth")))
        let neither = sut.truth(of: try fixture.proposition(age(50, at: #""ev_vanish""#, stage: "ev_birth")))
        
        // Then
        #expect(first == .open)
        #expect(second == .open)
        #expect(neither == .false)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The `time` field placing an event at the start of month 2 of a year.
    private static func midyear(_ year: Int) -> String {
        #""time": {"at": {"year": \#(year), "month": 2, "day": 1, "hour": 0}}"#
    }
    
    private func age(_ value: Int, at anchor: String, stage: String? = nil) -> String {
        let named = stage.map { #", "stage": "\#($0)""# } ?? ""
        
        return #"{"age": {"entity": "wood"\#(named), "value": \#(value), "at": \#(anchor)}}"#
    }
    
    private func across(_ span: String) -> String {
        let from = #"{"event": "ev_cave", "point": "start"}"#
        let to = #"{"event": "ev_cave", "point": "end"}"#
        
        return #"{"lived": {"entity": "wood", "from": \#(from), "to": \#(to), "value": \#(span)}}"#
    }
}
