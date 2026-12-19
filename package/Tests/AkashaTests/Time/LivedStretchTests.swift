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
    
    /// The woodcutter is calm from year 5 and angry from year 25, inside the cave, and two events lie inside it as
    /// well, in years 20 and 30.
    private static let moods = [
        TimeFixture.event(
            "ev_calm",
            #"\#(TimeFixture.year(5)), "duration": {"hour": 0}, "effects": [\#(mood("calm"))]"#
        ),
        TimeFixture.event(
            "ev_anger",
            #"\#(TimeFixture.year(25)), "duration": {"hour": 0}, "effects": [\#(mood("angry"))]"#
        ),
        TimeFixture.event("ev_early", #"\#(TimeFixture.year(20)), "duration": {"hour": 0}"#),
        TimeFixture.event("ev_late", #"\#(TimeFixture.year(30)), "duration": {"hour": 0}"#)
    ]
    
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
    
    @Test("a fluent read inside a lived stretch after a point a statement reads there is what personal order gives")
    func ordersInteriorTruth() throws {
        // Given
        let statement = TimeFixture.statement("st_angry", moodHolds("angry", at: "ev_early"))
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter + Self.moods + [statement])).supervaluation()
        
        // When
        let angry = sut.truth(of: try fixture.proposition(moodHolds("angry", at: "ev_late")))
        let calm = sut.truth(of: try fixture.proposition(moodHolds("calm", at: "ev_late")))
        
        // Then
        #expect(angry == .true)
        #expect(calm == .false)
    }
    
    @Test("a lapse across a lived stretch lies its span after the start in personal time")
    func lapsesInPersonalTime() throws {
        // Given
        let grudge = TimeFixture.event(
            "ev_grudge",
            #"\#(TimeFixture.year(5)), "duration": {"hour": 0}, "effects": [\#(Self.mood("angry", lasting: 30))]"#
        )
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter + [grudge])).supervaluation()
        
        // When
        let after = sut.truth(of: try fixture.proposition(moodHolds("angry", at: "ev_after")))
        
        // Then
        #expect(after == .true)
    }
    
    @Test("believing across a lived stretch holds until its lapse in personal time")
    func believesAcrossStretch() throws {
        // Given
        let claim = #"{"exists": {"entity": "wood", "at": "ev_before"}}"#
        let belief = #"{"kind": "believes", "entity": "wood", "that": \#(claim), "lasts": {"year": 30}}"#
        let told = TimeFixture.event(
            "ev_told",
            #"\#(TimeFixture.year(5)), "duration": {"hour": 0}, "effects": [\#(belief)]"#
        )
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter + [told])).supervaluation()
        
        // When
        let after = sut.truth(of: try fixture.proposition(
            #"{"believes": {"entity": "wood", "that": \#(claim), "at": "ev_after"}}"#
        ))
        
        // Then
        #expect(after == .true)
    }
    
    @Test("the ages a history gives after a lived stretch count the time lived, not the stretch's length")
    func readsAgesAfterStretch() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.woodcutter))
        
        // When
        let history = try sut.history()
        
        // Then
        let stage = StageKey(entity: "wood", start: "ev_birth")
        #expect(history.ages(of: stage, at: .event("ev_after", .start)) == AgeRange(least: 11, most: 11))
    }
    
    /// The grudge lasts 30 to 31 years of personal time from year 5 and the cave holds two to three hours of it, so it
    /// lapses at the cave's end plus the personal time still left: from hour 203037 up to hour 205200.
    @Test("a lapse across a lived stretch lies at the first instant its stage reaches the lapse's personal time")
    func placesLapseByPersonalTime() throws {
        // Given
        let grudge = TimeFixture.event(
            "ev_grudge",
            #"\#(TimeFixture.year(5)), "duration": {"hour": 0}, "effects": [\#(Self.mood("angry", lasting: 30))]"#
        )
        let sut = try TimePhase(canon: try fixture.canon(Self.woodcutter + [grudge])).history()
        
        // When
        let range = sut.timeRange(ofLapse: "ev_grudge", effect: 0, of: "wood", stage: nil)
        
        // Then
        #expect(range?.earliest == (try fixture.object(#"{"day": 31, "hour": 21, "month": 3, "year": 94}"#)))
        #expect(range?.latest == (try fixture.object(#"{"day": 1, "hour": 0, "month": 1, "year": 96}"#)))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// An effect setting the woodcutter's mood, lasting `years` where given.
    private static func mood(_ value: String, lasting years: Int? = nil) -> String {
        let lasts = years.map { #", "lasts": {"year": \#($0)}"# } ?? ""
        
        return #"{"kind": "attribute", "entity": "wood", "key": "mood", "value": "\#(value)"\#(lasts)}"#
    }
    
    private func moodHolds(_ value: String, at anchor: String) -> String {
        #"{"fluent": {"kind": "attribute", "entity": "wood", "key": "mood", "value": "\#(value)"}, "at": "\#(anchor)"}"#
    }
    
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
