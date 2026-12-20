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
    /// A form whose window may run past the granule it is taken in, the hours it holds, and the hours to read it at,
    /// `ev_anchor` at hour 30. January 31 starts at hour 720, February 28 at 1392 and March 1 at 1416.
    private static let unions: [(String, [Range<Int>], Range<Int>)] = [
        (#"{"part": "night"}"#, [21..<28, 45..<52, 69..<76, 93..<100, 117..<124], 24..<120),
        (#"{"at": {"day": 31}}"#, [720..<744], 696..<792),
        (#"{"at": {"day": 31}}"#, [2136..<2160], 2112..<2184),
        (#"{"at": {"day": 30}, "part": "morning"}"#, [702..<708], 672..<768),
        (#"{"at": {"day": 31}, "part": "night"}"#, [741..<748], 696..<792),
        (#"{"at": {"day": 31}, "part": "night"}"#, [], 1368..<1440),
        (#"{"at": {"day": 28}, "part": "night"}"#, [1413..<1420], 1368..<1440),
        (#"{"at": {"day": 31}, "part": {"calendar": "court", "part": "court_night"}}"#, [741..<748], 696..<792),
        (#"{"at": {"day": 31}, "part": {"calendar": "court", "part": "court_night"}}"#, [], 1368..<1440),
        (#"{"at": {"day": 28}, "part": {"calendar": "court", "part": "court_night"}}"#, [1413..<1420], 1368..<1440),
        (#"{"at": {"day": 28}, "part": {"calendar": "court", "part": "court_evening"}}"#, [1410..<1413], 1368..<1440),
        (
            #"{"after": "ev_anchor", "offset": {"least": {"day": 1}, "most": {"day": 2}}, "#
                + #""part": {"calendar": "court", "part": "court_night"}}"#,
            [69..<76, 93..<100],
            24..<120
        )
    ]
    /// The forms of `unions` without a range of granules.
    private static let periodics = unions.filter { !$0.0.contains("offset") }
    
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
    
    @Test("a window that may run past its granule holds a point exactly where its outside does not", arguments: unions)
    func complementsAUnionOfWindows(form: String, windows: [Range<Int>], hours: Range<Int>) throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let time = try self.time(form)
        let anchor = pin(table.node(.event("ev_anchor", .start)), at: 30)
            + pin(table.node(.event("ev_anchor", .end)), at: 30)
        let isInside = hours.map { hour in windows.contains { $0.contains(hour) } }
        
        // When
        let sides = hours.map { hour -> (inside: [TimeConstraint], outside: [TimeConstraint]) in
            let point = table.makeNode()
            let read = sut.windows(of: time, for: point)
            let pins = anchor + pin(point, at: hour)
            
            return (
                inside: [TimeConstraint(pins + read.flatMap { $0.membership(of: point) })],
                outside: [TimeConstraint(pins), TimeConstraint(alternatives: read.flatMap { $0.complement(of: point) })]
            )
        }
        
        // Then
        #expect(sides.map { isPlaceable($0.inside, table: table) } == isInside)
        #expect(sides.map { isPlaceable($0.outside, table: table) } == isInside.map { !$0 })
    }
    
    @Test("a form's windows listed over its period hold the hours its windows at nodes hold", arguments: periodics)
    func listsTheWindowsItReads(form: String, windows: [Range<Int>], hours: Range<Int>) throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let union = try #require(try sut.union(of: try timeForm(form)))
        
        // When
        let shared = try #require(try sut.intersection(of: [union, union]))
        
        // Then
        let listed = pieces(shared)
        let period = try #require(shared.first?.granularity.lattice).step
        #expect(
            hours.map { hour in listed.contains { $0.contains(hour % period) } }
                == hours.map { hour in windows.contains { $0.contains(hour) } }
        )
    }
    
    @Test("the instants a month 2 and a night share are one window per night in it, split where the month bounds it")
    func intersectsUnionsOverTheirCommonPeriod() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let unions = try [#"{"at": {"month": 2}}"#, #"{"part": "night"}"#].map { form in
            try #require(try sut.union(of: try timeForm(form)))
        }
        
        // When
        let shared = try #require(try sut.intersection(of: unions))
        
        // Then
        let windows = pieces(shared)
        #expect(windows.count == 29)
        #expect(windows.first == 744..<748)
        #expect(windows.dropFirst().first == 765..<772)
        #expect(windows.last == 1413..<1416)
        #expect(shared.allSatisfy { $0.granularity.lattice == Lattice(step: 2160, phase: 0) && $0.frame.origin == 0 })
    }
    
    @Test("a window crossing the end of the common period is split there, its rest at the period's start")
    func splitsAWindowAtThePeriod() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let forms = [
            #"{"at": {"day": 31}, "part": {"calendar": "court", "part": "court_night"}}"#,
            #"{"part": "night"}"#
        ]
        let unions = try forms.map { form in try #require(try sut.union(of: try timeForm(form))) }
        
        // When
        let shared = try #require(try sut.intersection(of: unions))
        
        // Then
        #expect(pieces(shared) == [0..<4, 741..<748, 2157..<2160])
    }
    
    @Test("forms whose windows in their common period pass period_windows are not read, and the limit is reached")
    func leavesUnionsPastTheLimitUnread() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let unions = try [#"{"at": {"month": 2}}"#, #"{"part": "night"}"#].map { form in
            try #require(try sut.union(of: try timeForm(form)))
        }
        let limits = ResourceLimits([.periodWindows: 10])
        
        // When
        let shared = try ResourceLimits.$current.withValue(limits) { try sut.intersection(of: unions) }
        
        // Then
        #expect(shared == nil)
        #expect(limits.reached == [.periodWindows])
    }
    
    @Test("unions whose common period passes Int's range are not read, and period_windows is reached")
    func leavesUnionsPastIntUnread() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let frame = try #require(try sut.union(of: try timeForm(#"{"part": "night"}"#))).frame
        let unions = [4_000_000_007, 4_000_000_009].map { per in
            WindowUnion(
                definitions: [],
                granularity: Granularity(grid: frame.grid, unit: .cycle(level: 3, per: per, startIndex: 0)),
                frame: frame,
                count: 1,
                range: nil,
                edges: .part(from: 0, to: 1, isToFromEnd: false)
            )
        }
        let limits = ResourceLimits()
        
        // When
        let shared = try ResourceLimits.$current.withValue(limits) { try sut.intersection(of: unions) }
        
        // Then
        #expect(shared == nil)
        #expect(limits.reached == [.periodWindows])
    }
    
    @Test("a range of granules is bounded by the first instant of its first window and the end of its last")
    func boundsARangeOfGranules() throws {
        // Given
        let table = PointTable()
        let sut = try reader(table)
        let form = #"{"after": "ev_anchor", "offset": {"least": {"day": 1}, "most": {"day": 2}}, "part": "night"}"#
        let union = try #require(try sut.union(of: try timeForm(form)))
        let anchor = pin(table.node(.event("ev_anchor", .start)), at: 30)
            + pin(table.node(.event("ev_anchor", .end)), at: 30)
        
        // When
        let bounds = try #require(try sut.bounds(of: union))
        
        // Then
        let atoms = anchor + union.definitions + bounds.definitions
        #expect(distance(to: bounds.lower.node, table: table, atoms: atoms) == exactly(69 - bounds.lower.offset))
        #expect(distance(to: bounds.upper.node, table: table, atoms: atoms) == exactly(100 - bounds.upper.offset))
        #expect(bounds.lower.isInclusive)
        #expect(!bounds.upper.isInclusive)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// A reader of the fixture's calendar, the reference, and of the court calendar on its hours.
    private func reader(_ table: PointTable) throws -> TimeFormReader {
        let canon = try fixture.canon([TimeFixture.calendar, TimeFixture.court])
        guard
            let reference = canon.record("cal")?.calendar,
            let grid = CalendarGrid(calendar: reference, tick: 1),
            let calendar = canon.record("court")?.calendar,
            let court = CalendarGrid(calendar: calendar, tick: 1)
        else {
            throw TimeOverflow()
        }
        
        return TimeFormReader(
            table: table,
            frames: [
                "cal": CalendarFrame(grid: grid, origin: 0, root: (calendar: "cal", offset: 0)),
                "court": CalendarFrame(grid: court, origin: 0, root: (calendar: "cal", offset: 0))
            ],
            reference: "cal"
        )
    }
    
    /// The one form of an event's `time` in a world with the fixture's calendars and the event `ev_anchor`.
    private func timeForm(_ text: String) throws -> TimeForm {
        try #require(try time(text).forms.first)
    }
    
    /// An event's `time` in a world with the fixture's calendars and the event `ev_anchor`.
    private func time(_ text: String) throws -> Time {
        let canon = try fixture.canon([
            TimeFixture.calendar,
            TimeFixture.court,
            TimeFixture.event("ev_anchor", ""),
            TimeFixture.event("ev_placed", #""time": \#(text)"#)
        ])
        
        return try #require(canon.record("ev_placed")?.event?.time)
    }
    
    /// The windows of unions each one window per granule from its start, as instants from the granule's start.
    private func pieces(_ unions: [WindowUnion]) -> [Range<Int>] {
        unions.compactMap { union in
            guard case let .part(from, to, false) = union.edges else { return nil }
            
            return from..<to
        }
    }
    
    /// Whether a placement meets every one of `constraints`.
    private func isPlaceable(_ constraints: [TimeConstraint], table: PointTable) -> Bool {
        TimeNetwork(nodeCount: table.count, constraints: constraints).outcome == .found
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
            .distance(from: 0, to: node)
    }
    
    private func exactly(_ instant: Int) -> DistanceRange {
        DistanceRange(least: Bound(instant), most: Bound(instant))
    }
}
