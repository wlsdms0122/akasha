//
//  TimeFormReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Time Form Reader Tests")
struct TimeFormReaderTests {
    // MARK: - Property
    /// A form, a span, and whether the form names a granule of the span's unit or a unit after it.
    private static let namings: [(String, String, Bool)] = [
        (#"{"at": {"year": 2, "month": 3, "day": 31}}"#, #"{"month": 1}"#, true),
        (#"{"at": {"year": 2}}"#, #"{"month": 1}"#, false),
        (#"{"at": {"month": 3}}"#, #"{"month": 1}"#, false),
        (#"{"after": "ev_anchor"}"#, #"{"day": 1}"#, false),
        (#"{"part": "night"}"#, #"{"day": 1}"#, false),
        (#"{"after": "ev_anchor", "offset": {"day": 2}}"#, #"{"week": 1}"#, true),
        (#"{"after": "ev_anchor", "offset": {"week": 2}}"#, #"{"week": 1}"#, true),
        (#"{"after": "ev_anchor", "offset": {"week": 2}}"#, #"{"day": 1}"#, false),
        (#"{"after": "ev_anchor", "offset": {"day": 1}, "part": "night"}"#, #"{"year": 1}"#, true)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a full date or an offset names a granule of the span's unit or one after it", arguments: namings)
    func namesGranulesAtOrAfterTheSpansUnit(form: String, span: String, isNaming: Bool) throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        
        // When
        let granule = try sut.granule(of: try timeForm(form), atOrAfterUnitOf: try self.span(span))
        
        // Then
        #expect((granule != nil) == isNaming)
    }
    
    @Test("a full date's granule starts at its date's granule")
    func placesTheGranuleOfAFullDate() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        
        // When
        let granule = try sut.granule(
            of: try timeForm(#"{"at": {"year": 1, "month": 2, "day": 3}}"#),
            atOrAfterUnitOf: try span(#"{"month": 1}"#)
        )
        
        // Then
        let found = try #require(granule)
        #expect(found.unit == .chain(level: 2))
        #expect(distance(to: found.start, table: table, atoms: found.definitions) == exactly((31 + 2) * 24))
    }
    
    @Test("a range offset's granule is any of the granules it places")
    func holdsARangeGranuleToTheGranulesPlaced() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let anchor = table.node(.event("ev_anchor", .end))
        let form = #"{"after": "ev_anchor", "offset": {"least": {"day": 1}, "most": {"day": 3}}}"#
        
        // When
        let granule = try #require(try sut.granule(of: try timeForm(form), atOrAfterUnitOf: try span(#"{"day": 1}"#)))
        
        // Then
        let atoms = pin(anchor, at: 30) + granule.definitions + granule.conditions
        let range = distance(to: granule.start, table: table, atoms: atoms)
        #expect(range == DistanceRange(least: Bound(48), most: Bound(96)))
    }
    
    @Test("the window at another granule start is the form's part list taken in that granule")
    func takesThePartListInTheGranuleAtANode() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let form = #"{"at": {"year": 1, "month": 1, "day": 1}, "part": "night"}"#
        let granule = try #require(try sut.granule(of: try timeForm(form), atOrAfterUnitOf: try span(#"{"day": 1}"#)))
        let start = table.makeNode()
        let point = table.makeNode()
        
        // When
        let window = try sut.window(of: granule, at: start)
        
        // Then
        let atoms = pin(start, at: 4 * 24) + window.membership(of: point)
        let range = distance(to: point, table: table, atoms: atoms)
        #expect(range == DistanceRange(least: Bound(4 * 24 + 21), most: Bound(5 * 24 + 4, isStrict: true)))
    }
    
    @Test("a span places a granule of a finer unit with its numbers kept, the last where its parent has fewer")
    func placesAGranuleOfAFinerUnit() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let granule = try #require(
            try sut.granule(
                of: try timeForm(#"{"at": {"year": 1, "month": 1, "day": 31}}"#),
                atOrAfterUnitOf: try span(#"{"month": 1}"#)
            )
        )
        let grid = granule.frame.grid
        
        // When
        let month = try sut.granule(
            placing: try SpanMeasure(try span(#"{"month": 1}"#), in: grid, isOrdinal: false),
            .after,
            from: granule
        )
        let year = try sut.granule(
            placing: try SpanMeasure(try span(#"{"year": 1}"#), in: grid, isOrdinal: false),
            .after,
            from: granule
        )
        
        // Then
        let atoms = granule.definitions + month.atoms + year.atoms
        #expect(distance(to: month.start, table: table, atoms: atoms) == exactly((31 + 27) * 24))
        #expect(distance(to: year.start, table: table, atoms: atoms) == exactly(2160 + 30 * 24))
    }
    
    @Test("without a naming form the granule is the span's unit's holding the point")
    func holdsThePointInTheSpansUnit() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let point = table.makeNode()
        
        // When
        let month = try sut.granule(holding: point, inUnitOf: try span(#"{"month": 1}"#))
        let week = try sut.granule(holding: point, inUnitOf: try span(#"{"week": 1}"#))
        
        // Then
        let atoms = pin(point, at: 1000) + month.definitions + week.definitions
        #expect(month.part == nil)
        #expect(distance(to: month.start, table: table, atoms: atoms) == exactly(31 * 24))
        #expect(distance(to: week.start, table: table, atoms: atoms) == exactly(35 * 24))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func reader(_ table: PointTable) throws -> TimeFormReader {
        guard let grid = CalendarGrid(calendar: try fixture.calendar(TimeFixture.calendar), tick: 1) else {
            throw TimeOverflow()
        }
        
        return TimeFormReader(table: table, frames: ["cal": CalendarFrame(grid: grid, origin: 0)], reference: "cal")
    }
    
    /// The one form of an event's `time` in a world with the fixture's calendar and the event `ev_anchor`.
    private func timeForm(_ text: String) throws -> TimeForm {
        let canon = try fixture.canon([
            TimeFixture.calendar,
            TimeFixture.event("ev_anchor", ""),
            TimeFixture.event("ev_placed", #""time": \#(text)"#)
        ])
        
        return try #require(canon.record("ev_placed")?.event?.time?.forms.first)
    }
    
    private func span(_ text: String) throws -> Span {
        let field = Field(value: .object(try fixture.object(text)), pointer: JSONPointer())
        
        return try #require(Span(field, reader: FormReader()))
    }
    
    private func pin(_ node: Int, at instant: Int) -> [TimeAtom] {
        [
            .difference(from: 0, to: node, most: Bound(instant)),
            .difference(from: node, to: 0, most: Bound(-instant))
        ]
    }
    
    private func distance(to node: Int, table: PointTable, atoms: [TimeAtom]) -> DistanceRange? {
        TimeNetwork(nodeCount: table.count, constraints: [TimeConstraint(atoms)])
            .solutions()
            .found
            .first?
            .distance(from: 0, to: node)
    }
    
    private func exactly(_ instant: Int) -> DistanceRange {
        DistanceRange(least: Bound(instant), most: Bound(instant))
    }
}
