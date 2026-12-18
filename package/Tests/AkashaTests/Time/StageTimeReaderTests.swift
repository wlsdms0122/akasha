//
//  StageTimeReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The constraints of stages and personal time, solved by the time phase that reads them.
@Suite("Stage Time Reader Tests")
struct StageTimeReaderTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    private static let ends = #"{"kind": "exists", "entity": "mara", "ends": true}"#
    private static let arrives = #"{"kind": "exists", "entity": "mara", "from": "ev_depart"}"#
    /// Mara is born at hour 0 of year 1, leaves at hour 0 of year 31 and arrives, as old as she left, at hour 0 of
    /// year 5.
    private static let traveller = [
        TimeFixture.calendar,
        mara,
        event("ev_arrive", #""time": \#(hour(5)), "effects": [\#(arrives)]"#),
        event("ev_birth", #""time": \#(hour(1)), "effects": [\#(born)]"#),
        event("ev_depart", #""time": \#(hour(31)), "effects": [\#(ends)]"#)
    ]
    /// Mara, born on day 5 of year 1 at an hour not known, on the eve and the day of the 73rd anniversary of that day,
    /// on a calendar that counts ages in months, whose lengths differ.
    private static let monthAge = [
        #"""
            {"type": "calendar", "id": "cal",
             "units": [{"name": "year"}, {"name": "month", "per": 3}, {"name": "day", "per": [31, 28, 31]},
                       {"name": "hour", "per": 24, "first": 0}],
             "age": {"unit": "month"}}
            """#,
        mara,
        event("ev_birth", #""time": {"at": {"year": 1, "month": 1, "day": 5}}, "effects": [\#(born)]"#),
        event("ev_birthday", #""time": {"at": {"year": 74, "month": 1, "day": 5, "hour": 0}}"#),
        event("ev_eve", #""time": {"at": {"year": 74, "month": 1, "day": 4, "hour": 23}}"#)
    ]
    /// Ren is born in year 1, is healed in year 2 in that stage, is cut in year 3 in a stage the cut does not name,
    /// stops in year 5, and comes back in year 10 from that stop: only the first stage holds the cut.
    private static let returner = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "ren", "kind": "person"}"#,
        event("ev_birth", #""time": \#(hour(1)), "effects": [{"kind": "exists", "entity": "ren"}]"#),
        event("ev_healed", #""time": \#(hour(2)), "effects": [\#(scar(false, stage: "ev_birth"))]"#),
        event("ev_cut", #""time": \#(hour(3)), "effects": [\#(scar(true))]"#),
        event("ev_stop", #""time": \#(hour(5)), "effects": [{"kind": "exists", "entity": "ren", "ends": true}]"#),
        event("ev_back", #""time": \#(hour(10)), "effects": [{"kind": "exists", "entity": "ren", "from": "ev_stop"}]"#)
    ]
    /// Ren is born in year 1, parts at year 2 into two halves from that stop, and is cut in year 3 in a stage the cut
    /// does not name, which either half holds.
    private static let halves = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "ren", "kind": "person"}"#,
        event("ev_birth", #""time": \#(hour(1)), "effects": [{"kind": "exists", "entity": "ren"}]"#),
        event("ev_part", #""time": \#(hour(2)), "effects": [{"kind": "exists", "entity": "ren", "ends": true}]"#),
        event("ev_a", #""time": \#(hour(2)), "effects": [{"kind": "exists", "entity": "ren", "from": "ev_part"}]"#),
        event("ev_b", #""time": \#(hour(2)), "effects": [{"kind": "exists", "entity": "ren", "from": "ev_part"}]"#),
        event("ev_cut", #""time": \#(hour(3)), "effects": [\#(scar(true))]"#)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a stage with no stop has no stop range")
    func placesNoStopOfStageWithoutStop() throws {
        // Given
        let question = Self.event("ev_q", #""time": \#(Self.hour(7, 12))"#)
        let sut = TimePhase(canon: try fixture.canon(Self.traveller + [question]))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.stopRange(of: StageKey(entity: "mara", start: "ev_arrive")) == nil)
    }
    
    @Test("an age counted in months of differing lengths is left undecided")
    func leavesMonthAgeUndecided() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.monthAge)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(
            #"{"age": {"entity": "mara", "value": 73, "at": "ev_birthday"}}"#
        ))
        
        // Then
        #expect(read == .undecided)
    }
    
    @Test("a stage's ages counted in months of differing lengths are not read")
    func readsNoMonthAges() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.monthAge))
        
        // When
        let history = try sut.history()
        
        // Then
        let stage = StageKey(entity: "mara", start: "ev_birth")
        #expect(history.ages(of: stage, at: .event("ev_birthday", .start)) == nil)
    }
    
    @Test("a place with no stage in a branch is not timeless there")
    func readsPlaceWithoutStageAsNotTimeless() throws {
        // Given
        let built = #"{"kind": "exists", "entity": "pl_harbor"}"#
        let canon = try fixture.canon([
            TimeFixture.calendar,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            #"{"type": "entity", "id": "pl_harbor", "kind": "place"}"#,
            #"{"type": "entity", "id": "pl_sea", "kind": "place"}"#,
            Self.event("ev_built", #""time": \#(Self.hour(1)), "branches": ["br_b"], "effects": [\#(built)]"#)
        ])
        let table = PointTable()
        let map = StageMap(canon: canon, table: table)
        let containment = PlaceContainment(canon: canon)
        let sut = StageTimeReader(
            map: map.reading(in: "br_a"),
            table: table,
            reader: TimeFormReader(table: table, frames: [:], reference: nil),
            containment: containment,
            stays: StayTable(canon: canon, table: table, map: map, containment: containment)
        )
        
        // When
        let harbor = sut.isTimeless("pl_harbor")
        let sea = sut.isTimeless("pl_sea")
        
        // Then
        #expect(!harbor)
        #expect(sea)
    }
    
    @Test("a change naming no stage counts in the stage that holds its event, and not in a later one")
    func readsChangeInStageHoldingIt() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.returner)).supervaluation()
        
        // When
        let first = sut.truth(of: try fixture.proposition(Self.scarred(stage: "ev_birth", year: 4)))
        let back = sut.truth(of: try fixture.proposition(Self.scarred(stage: "ev_back", year: 11)))
        
        // Then
        #expect(first == .true)
        #expect(back == .true)
    }
    
    @Test("a change that may mean a stage off the line counts on it only where it means one on it")
    func readsChangeOffLineAsAbsent() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.halves)).supervaluation()
        
        // When
        let first = sut.truth(of: try fixture.proposition(Self.scarred(stage: "ev_a", year: 4)))
        let second = sut.truth(of: try fixture.proposition(Self.scarred(stage: "ev_b", year: 4)))
        
        // Then
        #expect(first == .open)
        #expect(second == .open)
    }
    
    @Test("every reading of a change reads the one stage the history picks for it")
    func readsChangeUnderOnePick() throws {
        // Given
        let statement = TimeFixture.statement("st", #"{"not": \#(Self.scarred(stage: "ev_b", year: 4))}"#)
        let sut = TimePhase(canon: try fixture.canon(Self.halves + [statement])).supervaluation()
        
        // When
        let first = sut.truth(of: try fixture.proposition(Self.scarred(stage: "ev_a", year: 4)))
        
        // Then
        #expect(first == .true)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func event(_ id: String, _ fields: String) -> String {
        #"{"type": "event", "id": "\#(id)", "summary": "s"\#(fields.isEmpty ? "" : ", ")\#(fields)}"#
    }
    
    /// An hour of day 1 of a year.
    private static func hour(_ year: Int, _ hour: Int = 0) -> String {
        #"{"at": {"year": \#(year), "month": 1, "day": 1, "hour": \#(hour)}}"#
    }
    
    /// An attribute `scar` of Ren, in the stage `stage` names where it names one.
    private static func scar(_ value: Bool, stage: String? = nil) -> String {
        let named = stage.map { #", "stage": "\#($0)""# } ?? ""
        
        return #"{"kind": "attribute", "entity": "ren", "key": "scar", "value": \#(value)\#(named)}"#
    }
    
    /// Ren scarred, in the stage `stage` names, at some instant of a year.
    private static func scarred(stage: String, year: Int) -> String {
        #"{"fluent": \#(scar(true)), "stage": "\#(stage)", "at": {"at": {"year": \#(year)}}}"#
    }
}
