//
//  TimePhaseTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Time Phase Tests")
struct TimePhaseTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    
    /// Times whose numbers leave `Int`'s range, which no placement meets.
    private static let largeCounts = [
        #""time": {"at": {"year": 9007199254740991}}"#,
        #""time": {"at": {"year": -9007199254740991}}"#,
        #""time": {"at": {"year": 1}}, "duration": {"year": 9007199254740991}"#,
        #""time": {"after": "ev_b", "offset": {"year": 9007199254740991}}"#,
        #"""
        "time": [{"before": "ev_b"},
                 {"before": "ev_b", "offset": {"least": {"year": 0}, "most": {"year": 9007199254740991}}}]
        """#
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a participant entry's end lies where its to places it")
    func placesEntryEnd() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.mara,
            Self.event("ev_a", #"""
                "time": \#(Self.day(1)), "end": \#(Self.day(5)), "participants": [{"entity": "mara", "to": "ev_b"}]
                """#),
            Self.event("ev_b", #""time": {"after": {"event": "ev_a", "point": "start"}, "offset": {"day": 2}}"#)
        ]))
        
        // When
        let range = try sut.history().timeRange(of: .entry("ev_a", index: 0, .end))
        
        // Then
        #expect(range.earliest == fixture.date(1, 1, 3, 0))
        #expect(range.latest == fixture.date(1, 1, 3, 23))
    }
    
    @Test("granule counts past Int's range are counted exactly and leave a history", arguments: largeCounts)
    func acceptsLargeCounts(fields: String) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon([
            TimeFixture.calendar,
            Self.event("ev_a", fields),
            Self.event("ev_b", #""time": \#(Self.day(1))"#)
        ]))
        
        // When
        // Then
        #expect(throws: Never.self) { try sut.history() }
    }
    
    @Test("a world whose calendars have no age makes no node or constraint to count ages from")
    func countsAgesWithoutBases() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            Self.mara,
            Self.event("ev_birth", #"""
                "time": {"at": {"year": 1, "month": 1, "day": 1}}, "effects": [{"kind": "exists", "entity": "mara"}]
                """#),
            Self.event("ev_q", #""time": {"at": {"year": 2, "month": 1, "day": 1, "hour": 0}}"#),
            Self.statement("st_a", #"{"age": {"entity": "mara", "value": 1, "at": "ev_q"}}"#),
            Self.statement("st_b", #"{"not": {"age": {"entity": "mara", "value": 5, "at": {"at": {"year": 3}}}}}"#)
        ]
        
        // When
        let sut = TimePhase(canon: try fixture.canon(records))
        
        // Then
        // The counts of the records' own constraints, atoms and nodes, which the reading of ages leaves as they are.
        let atoms = sut.constraints.flatMap(\.formula.atoms)
        #expect(sut.constraints.count == 10)
        #expect(atoms.count == 27)
        #expect(sut.network().nodeCount == 10)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// An event of `fields`, which may be none.
    private static func event(_ id: String, _ fields: String) -> String {
        #"{"type": "event", "id": "\#(id)", "summary": "s"\#(fields.isEmpty ? "" : ", ")\#(fields)}"#
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        #"{"type": "statement", "id": "\#(id)", "holds": \#(proposition)}"#
    }
    
    /// A time form naming a day of month 1 of year 1.
    private static func day(_ day: Int) -> String {
        #"{"at": {"year": 1, "month": 1, "day": \#(day)}}"#
    }
}
