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
        // Kael is angry every night after year 4 in every history, so he is angry at some night.
        (people + [angering("ev_anger", year: 4)], #"{"not": \#(fluent("angry", at: nights))}"#, .false),
        // Kael is never angry, so at no night.
        (people, #"{"not": \#(fluent("angry", at: nights))}"#, .true)
    ]
    
    /// The bounds of each window and the stages of each group, on nodes 0 to 5, a bound allowed where `true`.
    private static let layouts: [(lowers: [(Int, Bool)], uppers: [(Int, Bool)], groups: [[StageFrame]])] = [
        ([(0, true)], [(1, false)], [[frame(2, 3)], [frame(4, 5)]]),
        ([(0, false)], [], [[frame(1, 2)], [frame(nil, 3), frame(4, nil)]]),
        ([], [(0, true)], [[frame(nil, 1)], [frame(nil, 2), frame(3, 4)]]),
        ([(0, true)], [(1, true)], [[frame(2, 3), frame(4, 5)]]),
        ([(0, true)], [(1, true)], [[frame(2, nil)], [frame(3, 4), frame(nil, 5)]]),
        ([(0, true), (1, false)], [(2, false)], [[frame(3, 4)], [frame(5, nil)]]),
        ([(0, true)], [(1, false)], [[frame(nil, nil)], [frame(2, 3), frame(4, 5)]]),
        ([(0, true)], [(1, true)], [[], [frame(2, 3)]])
    ]
    
    /// The bounds of each window and the stretches of each group, on nodes 0 to 5: a bound is allowed where `true`,
    /// and a stretch with a condition holds where node 5 is not after node 4.
    private static let stretches: [(lowers: [(Int, Bool)], uppers: [(Int, Bool)], groups: [[Stretch]])] = [
        ([(0, true)], [(1, true)], [[(nil, (2, false), false), ((3, false), nil, false)]]),
        ([(0, false)], [(1, false)], [[((2, false), (3, false), false)], [((4, true), nil, true)]]),
        ([], [(0, true)], [[(nil, (1, false), true), ((2, false), nil, false)], [(nil, (3, true), false)]]),
        ([(0, true)], [], [[(nil, nil, true), ((1, false), (2, true), false)], [((3, false), nil, false)]]),
        ([], [], [[(nil, (0, false), false)], [((1, false), nil, false)]])
    ]
    /// A harbor built on day 1, a wharf that falls on day 8, and a ship with a cabin that docks at one of them on day 5
    /// and sails on day 15.
    private static let harbor = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "pl_harbor", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_wharf", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_sea", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_ship", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_cabin", "kind": "place", "within": "pl_ship"}"#,
        event("ev_harbor_built", #"\#(TimeFixture.day(1)), "effects": [\#(exists("pl_harbor"))]"#),
        event("ev_wharf_built", #"\#(TimeFixture.day(1)), "effects": [\#(exists("pl_wharf"))]"#),
        event("ev_wharf_falls", #"\#(TimeFixture.day(8)), "effects": [\#(exists("pl_wharf", ends: true))]"#),
        event("ev_sails", #"\#(TimeFixture.day(15)), "effects": [\#(move("pl_sea"))]"#)
    ]
    /// Where the cabin is on day 10, with its truth, the ship docked where `place` says: a ship docked at a place that
    /// is gone by then is in it no more.
    private static let docked: [(place: String, isVisiting: Bool, proposition: String, truth: Truth)] = [
        ("pl_harbor", false, cabin(in: "pl_harbor"), .true),
        ("pl_harbor", false, #"{"not": \#(cabin(in: "pl_harbor"))}"#, .false),
        ("pl_wharf", false, cabin(in: "pl_wharf"), .false),
        ("pl_wharf", false, #"{"not": \#(cabin(in: "pl_wharf"))}"#, .true),
        ("pl_wharf", true, cabin(in: "pl_harbor"), .true)
    ]
    /// A form that is a union of windows, every window it holds from the year before year 1 to the end of year 1 in
    /// hours, `ev_anchor` at hour 30, and the hours a set's bounds lie at. January 31 starts at hour 720, February 28
    /// at 1392 and March 28 at 2064; a year is 2160 hours.
    private static let unions: [(form: String, windows: [Range<Int>], hours: [Int])] = [
        (#"{"part": "night"}"#, [-3..<4, 21..<28, 45..<52, 69..<76, 93..<100], [20, 21, 27, 28, 40, 45]),
        (#"{"at": {"day": 31}}"#, [-24..<0, 720..<744, 2136..<2160], [700, 720, 743, 744, 760, 2136]),
        (#"{"at": {"day": 30}, "part": "morning"}"#, [-42..<(-36), 702..<708, 2118..<2124], [690, 702, 707, 708, 750]),
        (#"{"at": {"day": 31}, "part": "night"}"#, [-3..<4, 741..<748, 2157..<2164], [740, 741, 744, 747, 748, 1400]),
        (
            #"{"at": {"day": 28}, "part": "night"}"#,
            [-75..<(-68), 669..<676, 1413..<1420, 2085..<2092],
            [670, 676, 1400, 1413, 1419, 1420]
        ),
        (
            #"{"at": {"day": 31}, "part": {"calendar": "court", "part": "court_night"}}"#,
            [-3..<4, 741..<748, 2157..<2164],
            [740, 741, 744, 747, 748, 1400]
        ),
        (
            #"{"at": {"day": 28}, "part": {"calendar": "court", "part": "court_night"}}"#,
            [-75..<(-68), 669..<676, 1413..<1420, 2085..<2092],
            [670, 676, 1400, 1413, 1419, 1420]
        ),
        (
            #"{"at": {"day": 28}, "part": {"calendar": "court", "part": "court_evening"}}"#,
            [-78..<(-75), 666..<669, 1410..<1413, 2082..<2085],
            [1400, 1410, 1412, 1413, 1500]
        ),
        (
            #"{"after": "ev_anchor", "offset": {"least": {"day": 1}, "most": {"day": 2}}, "part": "night"}"#,
            [69..<76, 93..<100],
            [24, 69, 75, 76, 93, 100]
        ),
        (
            #"{"after": "ev_anchor", "offset": {"least": {"day": 1}, "most": {"day": 2}}, "#
                + #""part": {"calendar": "court", "part": "court_night"}}"#,
            [69..<76, 93..<100],
            [24, 69, 75, 76, 93, 100]
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a negated window whose instants are not one interval rules out every history where an instant holds it")
    func refusesNights() throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(Self.people + [
            Self.angering("ev_anger", year: 4),
            Self.statement("st", #"{"not": \#(Self.fluent("angry", at: Self.nights))}"#)
        ]))
        
        // When
        let refusal = #expect(throws: PhaseRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal != nil)
    }
    
    @Test("a proposition over a window is true or false as its instants decide", arguments: readings)
    func readsTruth(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a window lies before or after a personal point only where the point is read so")
    func keepsPointCondition() throws {
        // Given
        let reader = try reader(PointTable())
        let sut = StageWindow(
            definitions: [],
            lowers: [(node: 0, isInclusive: true)],
            uppers: [(node: 1, isInclusive: true)]
        )
        let point = PersonalPoint(node: 2, origin: 3, condition: .never)
        
        // When
        let precedes = sut.precedes(point, isStrict: true, reader: reader)
        let follows = sut.follows(point, isStrict: true, reader: reader)
        
        // Then
        #expect(precedes.constraint.isNever)
        #expect(follows.constraint.isNever)
    }
    
    @Test("a window meets a stage of each group exactly where an instant of it lies in one", arguments: 0..<8)
    func meetsGroupsExactly(layout: Int) throws {
        // Given
        let reader = try reader(PointTable())
        let (lowers, uppers, groups) = Self.layouts[layout]
        let sut = StageWindow(
            definitions: [],
            lowers: lowers.map { (node: $0.0, isInclusive: $0.1) },
            uppers: uppers.map { (node: $0.0, isInclusive: $0.1) }
        )
        
        // When
        let meeting = sut.meeting(.all(groups.map { .any($0.map { InstantSet($0) }) }), reader: reader)
        
        // Then
        let misread = (0..<(1 << 12)).filter { code in
            let values = (0..<6).map { (code >> (2 * $0)) & 3 }
            
            return isMet(meeting.constraint.formula, values) != isMeeting(lowers, uppers, groups, values)
        }
        #expect(misread.isEmpty)
    }
    
    @Test("a window meets a stretch of each group exactly where an instant of it lies in one", arguments: 0..<5)
    func meetsStretchesExactly(layout: Int) throws {
        // Given
        let reader = try reader(PointTable())
        let (lowers, uppers, groups) = Self.stretches[layout]
        let sut = StageWindow(
            definitions: [],
            lowers: lowers.map { (node: $0.0, isInclusive: $0.1) },
            uppers: uppers.map { (node: $0.0, isInclusive: $0.1) }
        )
        
        // When
        let meeting = sut.meeting(Self.set(groups), reader: reader)
        
        // Then
        let misread = (0..<(1 << 12)).filter { code in
            let values = (0..<6).map { (code >> (2 * $0)) & 3 }
            
            return isMet(meeting.constraint.formula, values) != isMeeting(lowers, uppers, groups, values)
        }
        #expect(misread.isEmpty)
    }
    
    @Test("a window narrowed into a set reads its instants in a stretch of each exactly", arguments: 0..<5)
    func readsGroupedWindowsExactly(layout: Int) throws {
        // Given
        let reader = try reader(PointTable())
        let (lowers, uppers, groups) = Self.stretches[layout]
        let sut = StageWindow(
            definitions: [],
            lowers: lowers.map { (node: $0.0, isInclusive: $0.1) },
            uppers: uppers.map { (node: $0.0, isInclusive: $0.1) }
        ).narrowed(into: Self.set(Array(groups.prefix(1))), from: 0)
        
        // When
        let some = sut.meeting(Self.set(Array(groups.dropFirst())), reader: reader)
        let none = sut.missing(Self.set(Array(groups.dropFirst())), reader: reader)
        let empty = sut.emptiness(reader: reader)
        
        // Then
        let misread = (0..<(1 << 12)).filter { code in
            let values = (0..<6).map { (code >> (2 * $0)) & 3 }
            let meets = isMeeting(lowers, uppers, groups, values)
            let holds = isMeeting(lowers, uppers, Array(groups.prefix(1)), values)
            
            return isMet(some.constraint.formula, values) != meets
                || isMet(none.constraint.formula, values) == meets
                || isMet(empty.constraint.formula, values) == holds
        }
        #expect(misread.isEmpty)
    }
    
    @Test("a window narrowed into a set lies before or after a point exactly where its instants do", arguments: 0..<5)
    func ordersGroupedWindowsExactly(layout: Int) throws {
        // Given
        let reader = try reader(PointTable())
        let (lowers, uppers, groups) = Self.stretches[layout]
        let sut = StageWindow(
            definitions: [],
            lowers: lowers.map { (node: $0.0, isInclusive: $0.1) },
            uppers: uppers.map { (node: $0.0, isInclusive: $0.1) }
        ).narrowed(into: Self.set(groups), from: 0)
        let point = PersonalPoint(node: 3, origin: 0)
        
        // When
        let read = [false, true].flatMap { isStrict in
            [
                (isBefore: true, isStrict: isStrict, form: sut.precedes(point, isStrict: isStrict, reader: reader)),
                (isBefore: false, isStrict: isStrict, form: sut.follows(point, isStrict: isStrict, reader: reader))
            ]
        }
        
        // Then
        let misread = (0..<(1 << 12)).filter { code in
            let values = (0..<6).map { (code >> (2 * $0)) & 3 }
            
            return read.contains { entry in
                let isOrdered = (-1...7).allSatisfy { instant in
                    let at = 2 * values[point.node]
                    let lies = entry.isBefore
                        ? (entry.isStrict ? instant < at : instant <= at)
                        : (entry.isStrict ? at < instant : at <= instant)
                    
                    return lies || !isHolding(instant, lowers, uppers, groups, values)
                }
                
                return isMet(entry.form.constraint.formula, values) != isOrdered
            }
        }
        #expect(misread.isEmpty)
    }
    
    @Test("a window past a mover is read where its stays put the mover", arguments: 0..<5)
    func readsPastMover(index: Int) throws {
        // Given
        let (place, isVisiting, proposition, truth) = Self.docked[index]
        let docks = Self.event("ev_docks", #"\#(TimeFixture.day(5)), "effects": [\#(Self.move(place))]"#)
        let visit = Self.event(
            "ev_visit",
            #"\#(TimeFixture.day(10)), "place": "pl_harbor", "participants": [{"entity": "pl_ship"}]"#
        )
        let records = Self.harbor + [docks] + (isVisiting ? [visit] : [])
        let sut = TimePhase(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a union of windows holds an instant of a set exactly where its first one in the set does", arguments: 0..<10)
    func readsUnionsExactly(index: Int) throws {
        // Given
        let (form, windows, hours) = Self.unions[index]
        let table = PointTable()
        let reader = try reader(table)
        let union = try #require(try union(of: form, reader: reader))
        let bounds = hours.map { _ in table.makeNode() }
        let anchor = [table.node(.event("ev_anchor", .start)), table.node(.event("ev_anchor", .end))]
        let pins = zip(bounds + anchor, hours + [30, 30]).flatMap { pin($0, at: $1) } + union.definitions
        
        // When
        let read = Self.sets(count: hours.count).map { set in
            let sut = StageWindow(
                definitions: [],
                lowers: set.lowers.map { (node: bounds[$0.0], isInclusive: $0.1) },
                uppers: set.uppers.map { (node: bounds[$0.0], isInclusive: $0.1) },
                unions: [union]
            )
            
            return (set: set, none: sut.emptiness(reader: reader), some: sut.meeting(.every, reader: reader))
        }
        
        // Then
        let misread = read.filter { entry in
            let isMeeting = Self.isMeeting(entry.set.lowers, entry.set.uppers, hours, windows)
            
            return isPlaceable([TimeConstraint(pins)] + entry.some.constraints, table: table) != isMeeting
                || isPlaceable([TimeConstraint(pins)] + entry.none.constraints, table: table) == isMeeting
        }
        #expect(misread.isEmpty, "\(misread.map(\.set))")
    }
    
    @Test("a free bound of a set that misses a union of windows ranges exactly as the windows allow", arguments: 0..<10)
    func rangesUnionsExactly(index: Int) throws {
        // Given
        let (form, windows, hours) = Self.unions[index]
        let table = PointTable()
        let reader = try reader(table)
        let union = try #require(try union(of: form, reader: reader))
        let anchor = [table.node(.event("ev_anchor", .start)), table.node(.event("ev_anchor", .end))]
        let pins = anchor.flatMap { pin($0, at: 30) } + union.definitions
        let cap = windows.map(\.upperBound).max() ?? 0
        
        // When
        let read = hours.flatMap { hour in
            [true, false].map { isLowerFree in
                let fixed = table.makeNode()
                let free = table.makeNode()
                let (lower, upper) = isLowerFree ? (free, fixed) : (fixed, free)
                let sut = StageWindow(
                    definitions: [],
                    lowers: [(node: lower, isInclusive: true)],
                    uppers: [(node: upper, isInclusive: false)],
                    unions: [union]
                )
                let held: [TimeAtom] = pin(fixed, at: hour) + [
                    .difference(from: upper, to: lower, most: Bound(0)),
                    isLowerFree
                        ? .difference(from: free, to: 0, most: Bound(0))
                        : .difference(from: 0, to: free, most: Bound(BigInteger(cap)))
                ]
                let none = sut.emptiness(reader: reader)
                let constraints = [TimeConstraint(pins + held)] + none.constraints
                let network = TimeNetwork(nodeCount: table.count, constraints: constraints)
                
                return (hour: hour, isLowerFree: isLowerFree, range: network.solutions().distance(from: 0, to: free))
            }
        }
        
        // Then
        let misread = read.filter { entry in
            entry.range != Self.range(isLowerFree: entry.isLowerFree, hour: entry.hour, cap: cap, windows: windows)
        }
        #expect(misread.isEmpty, "\(misread.map { ($0.hour, $0.isLowerFree) })")
    }
    
    @Test("a window misses the stretch from the start read up to an end exactly", arguments: [false, true])
    func missesStretchExactly(isEndedEarlier: Bool) throws {
        // Given
        let table = PointTable()
        let nodes = (0..<6).map { _ in table.makeNode() }
        let (first, second, end, choice, lower, upper) = (nodes[0], nodes[1], nodes[2], nodes[3], nodes[4], nodes[5])
        let reader = try reader(table)
        let union = try #require(try union(of: Self.nights, reader: reader))
        let chosen = TimeFormula.atom(.difference(from: 0, to: choice, most: Bound(0)))
        let starts = [
            PersonalPoint(node: first, origin: 0, condition: chosen),
            PersonalPoint(node: second, origin: 0, condition: .atom(.difference(from: choice, to: 0, most: Bound(-1))))
        ]
        let ending: PersonalStretch.Point = (readings: [PersonalPoint(node: end, origin: 0)], absent: .never)
        let stretch = PersonalStretch(
            start: (readings: starts, absent: .never),
            ends: [.change(ending, given: .always)],
            isEndedEarlier: isEndedEarlier
        )
        let placer = PersonalPointPlacer(origin: 0, reader: reader, table: table)
        let nights = StageWindow(definitions: union.definitions, lowers: [], uppers: [], unions: [union])
        let interval = StageWindow(
            definitions: [],
            lowers: [(node: lower, isInclusive: true)],
            uppers: [(node: upper, isInclusive: false)]
        )
        
        // When
        let instants = stretch.instants(placed: placer.placed)
        let missed = [nights, interval].flatMap { sut in
            [
                sut.misses(stretch, reader: reader),
                sut.missing(instants, reader: reader).and(DefinitionalForm(.always, definitions: placer.definitions))
            ]
        }
        
        // Then
        let hours = [20, 21, 25, 28, 30]
        let placements = hours.flatMap { one in
            hours.flatMap { other in hours.flatMap { ending in [0, 1].map { [one, other, ending, $0] } } }
        }
        let windows: [[Range<Int>]] = [[(-3)..<4, 21..<28, 45..<52], [21..<28]].flatMap { [$0, $0] }
        let misread = placements.filter { values in
            let start = values[3] == 0 ? values[0] : values[1]
            let stop = isEndedEarlier || values[2] >= start ? values[2] : nil
            let pins = zip(nodes, values + [21, 28]).flatMap { pin($0, at: $1) }
            let isEmpty = isEndedEarlier ? values[2] <= start : values[2] == start
            
            return zip(missed, windows).contains { constraint, windows in
                let isMissing = isEmpty || !Self.isMeeting(start, stop, windows)
                let constraints = [TimeConstraint(pins + union.definitions)] + constraint.constraints
                
                return isPlaceable(constraints, table: table) != isMissing
            }
        }
        #expect(misread.isEmpty, "\(misread)")
    }
    
    @Test("a union of windows lies before or after a point exactly where its instants in a set do", arguments: 0..<10)
    func ordersUnionsExactly(index: Int) throws {
        // Given
        let (form, windows, hours) = Self.unions[index]
        let table = PointTable()
        let reader = try reader(table)
        let union = try #require(try union(of: form, reader: reader))
        let bounds = hours.map { _ in table.makeNode() }
        let shifted = table.makeNode()
        let anchor = [table.node(.event("ev_anchor", .start)), table.node(.event("ev_anchor", .end))]
        let pins = zip(bounds + anchor + [shifted], hours + [30, 30, -5]).flatMap { pin($0, at: $1) }
        let indices = Array(hours.indices)
        let sets: [Bounds] = [(lowers: [], uppers: [])] + indices.map { (lowers: [($0, true)], uppers: []) }
            + indices.map { (lowers: [], uppers: [($0, true)]) }
        
        // When
        let read = sets.flatMap { set in
            indices.flatMap { point in
                [false, true].flatMap { isStrict in
                    let sut = StageWindow(
                        definitions: [],
                        lowers: set.lowers.map { (node: bounds[$0.0], isInclusive: $0.1) },
                        uppers: set.uppers.map { (node: bounds[$0.0], isInclusive: $0.1) },
                        unions: [union]
                    )
                    // The point is read in its own personal time where it is odd, its node shifted with its origin.
                    let node = point.isMultiple(of: 2) ? bounds[point] : table.makeNode()
                    let origin = point.isMultiple(of: 2) ? 0 : shifted
                    let placed = point.isMultiple(of: 2) ? [] : pin(node, at: hours[point] - 5)
                    let personal = PersonalPoint(node: node, origin: origin)
                    
                    return [
                        (
                            read: sut.precedes(personal, isStrict: isStrict, reader: reader),
                            isHeld: !Self.isMeeting(set.lowers + [(point, isStrict)], set.uppers, hours, windows),
                            placed: placed
                        ),
                        (
                            read: sut.follows(personal, isStrict: isStrict, reader: reader),
                            isHeld: !Self.isMeeting(set.lowers, set.uppers + [(point, isStrict)], hours, windows),
                            placed: placed
                        )
                    ]
                }
            }
        }
        
        // Then
        let misread = read.indices.filter { index in
            let entry = read[index]
            let given = [TimeConstraint(pins + entry.placed + union.definitions)] + entry.read.definitions
            
            return isPlaceable(given + [entry.read.constraint], table: table) != entry.isHeld
        }
        #expect(misread.isEmpty, "\(misread)")
    }
    
    @Test("a union of windows holds a point alone exactly where its reading over a set does", arguments: 0..<10)
    func readsPointsAlike(index: Int) throws {
        // Given
        let (form, windows, hours) = Self.unions[index]
        let table = PointTable()
        let reader = try reader(table)
        let named = try time(form)
        let union = try #require(try union(of: form, reader: reader))
        let anchor = [table.node(.event("ev_anchor", .start)), table.node(.event("ev_anchor", .end))]
        let probes = Array(Set(hours.flatMap { [$0 - 1, $0, $0 + 1] })).sorted()
        
        // When
        let read = probes.map { hour in
            let point = table.makeNode()
            let forms = named.forms.map { reader.window(of: $0, for: point) }
            let sut = StageWindow(
                definitions: [],
                lowers: [(node: point, isInclusive: true)],
                uppers: [(node: point, isInclusive: true)],
                unions: [union]
            )
            let pins = zip(anchor + [point], [30, 30, hour]).flatMap { pin($0, at: $1) }
            
            return (
                hour: hour,
                pins: TimeConstraint(pins + union.definitions),
                inside: TimeConstraint(forms.flatMap { $0.membership(of: point) }),
                outside: TimeConstraint(formula: .any(forms.map {
                    TimeConstraint(alternatives: $0.complement(of: point)).formula
                })),
                some: sut.meeting(.every, reader: reader),
                none: sut.emptiness(reader: reader)
            )
        }
        
        // Then
        let misread = read.filter { entry in
            let isHeld = windows.contains { $0.contains(entry.hour) }
            let readings = [
                isPlaceable([entry.pins, entry.inside], table: table),
                isPlaceable([entry.pins] + entry.some.constraints, table: table),
                !isPlaceable([entry.pins, entry.outside], table: table),
                !isPlaceable([entry.pins] + entry.none.constraints, table: table)
            ]
            
            return readings.contains { $0 != isHeld }
        }
        #expect(misread.isEmpty, "\(misread.map(\.hour))")
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The cabin in `place` at some instant of day 10.
    private static func cabin(in place: String) -> String {
        let day = #"{"at": {"year": 1, "month": 1, "day": 10}}"#
        
        return #"{"located": {"entity": "pl_cabin", "place": "\#(place)", "at": \#(day)}}"#
    }
    
    private typealias Stretch = (lower: (Int, Bool)?, upper: (Int, Bool)?, isConditional: Bool)
    /// A set's bounds, each the index of an hour and whether it is allowed.
    private typealias Bounds = (lowers: [(Int, Bool)], uppers: [(Int, Bool)])
    
    /// The sets over `count` hours: no lower bound, one at each hour, or two at neighboring hours in either order, and
    /// no upper bound or one at each hour, each bound allowed or not.
    private static func sets(count: Int) -> [Bounds] {
        let edges = (0..<count).flatMap { [($0, true), ($0, false)] }
        let pairs = (1..<count).flatMap { [[($0 - 1, true), ($0, false)], [($0, true), ($0 - 1, false)]] }
        let lowers = [[]] + edges.map { [$0] } + pairs
        let uppers = [[]] + edges.map { [$0] }
        
        return lowers.flatMap { lower in uppers.map { (lowers: lower, uppers: $0) } }
    }
    
    /// Whether an instant of one of `windows` lies after each of `lowers` and before each of `uppers`, at the hours
    /// they index. Instants are counted in half hours, so an edge not allowed moves half an hour inward.
    private static func isMeeting(
        _ lowers: [(Int, Bool)],
        _ uppers: [(Int, Bool)],
        _ hours: [Int],
        _ windows: [Range<Int>]
    ) -> Bool {
        windows.contains { window in
            let least = ([2 * window.lowerBound] + lowers.map { 2 * hours[$0.0] + ($0.1 ? 0 : 1) }).max() ?? 0
            let most = ([2 * window.upperBound - 1] + uppers.map { 2 * hours[$0.0] - ($0.1 ? 0 : 1) }).min() ?? 0
            
            return least <= most
        }
    }
    
    /// Whether an instant of one of `windows` lies from `start` up to and not including `stop`, or past `start` where
    /// it is `nil`, counted in half hours.
    private static func isMeeting(_ start: Int, _ stop: Int?, _ windows: [Range<Int>]) -> Bool {
        windows.contains { window in
            let most = min(2 * window.upperBound - 1, stop.map { 2 * $0 - 1 } ?? .max)
            
            return max(2 * window.lowerBound, 2 * start) <= most
        }
    }
    
    /// The hours a free bound of a set may lie at where the set holds no instant of `windows`: the set runs from 0 or
    /// more up to `hour`, not included, where `isLowerFree`, and from `hour` up to at most `cap` otherwise.
    private static func range(isLowerFree: Bool, hour: Int, cap: Int, windows: [Range<Int>]) -> DistanceRange {
        let free = isLowerFree ? Array(0...hour) : Array(hour...cap)
        let missing = free.filter { bound in
            let (lower, upper) = isLowerFree ? (bound, hour) : (hour, bound)
            
            return !windows.contains { max(lower, $0.lowerBound) < min(upper, $0.upperBound) }
        }
        
        return DistanceRange(
            least: missing.min().map { Bound(BigInteger($0)) },
            most: missing.max().map { Bound(BigInteger($0)) }
        )
    }
    
    /// A reader of the fixture's calendar, the reference, and of the court calendar on its hours.
    private func reader(_ table: PointTable) throws -> TimeFormReader {
        let canon = try fixture.canon([TimeFixture.calendar, TimeFixture.court])
        let grid = CalendarGrid(calendar: try #require(canon.record("cal")?.calendar), tick: 1)
        let court = CalendarGrid(calendar: try #require(canon.record("court")?.calendar), tick: 1)
        
        return TimeFormReader(
            table: table,
            frames: [
                "cal": CalendarFrame(grid: grid, origin: 0, root: (calendar: "cal", offset: 0)),
                "court": CalendarFrame(grid: court, origin: 0, root: (calendar: "cal", offset: 0))
            ],
            reference: "cal"
        )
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
    
    /// The union of windows the form `text` names.
    private func union(of text: String, reader: TimeFormReader) throws -> WindowUnion? {
        try time(text).forms.compactMap { reader.union(of: $0) }.first
    }
    
    /// Whether a placement meets every one of `constraints`.
    private func isPlaceable(_ constraints: [TimeConstraint], table: PointTable) -> Bool {
        TimeNetwork(nodeCount: table.count, constraints: constraints).outcome == .found
    }
    
    /// The atoms that place `node` at `instant`.
    private func pin(_ node: Int, at instant: Int) -> [TimeAtom] {
        [
            .difference(from: 0, to: node, most: Bound(BigInteger(instant))),
            .difference(from: node, to: 0, most: Bound(BigInteger(-instant)))
        ]
    }
    
    /// The instants that lie in a stretch of each group.
    private static func set(_ groups: [[Stretch]]) -> InstantSet {
        .all(groups.map { group in .any(group.map { .stretch(stretch($0)) }) })
    }
    
    private static func stretch(_ stretch: Stretch) -> TimeStretch {
        TimeStretch(
            lower: stretch.lower.map { (node: $0.0, isInclusive: $0.1) },
            upper: stretch.upper.map { (node: $0.0, isInclusive: $0.1) },
            condition: stretch.isConditional ? TimeConstraint([.difference(from: 4, to: 5, most: Bound(0))]) : .always
        )
    }
    
    /// Whether an instant lies in the window and in a stretch of each group whose condition holds, checked on whole
    /// and half instants as `isMeeting(_:_:_:_:)` with stages is.
    private func isMeeting(
        _ lowers: [(Int, Bool)],
        _ uppers: [(Int, Bool)],
        _ groups: [[Stretch]],
        _ values: [Int]
    ) -> Bool {
        (-1...7).contains { isHolding($0, lowers, uppers, groups, values) }
    }
    
    /// Whether the instant lies in the window and in a stretch of each group whose condition holds.
    private func isHolding(
        _ instant: Int,
        _ lowers: [(Int, Bool)],
        _ uppers: [(Int, Bool)],
        _ groups: [[Stretch]],
        _ values: [Int]
    ) -> Bool {
        isBetween(instant, lowers, uppers, values) && groups.allSatisfy { group in
            group.contains { stretch in
                let bounds = (stretch.lower.map { [$0] } ?? [], stretch.upper.map { [$0] } ?? [])
                
                return (!stretch.isConditional || values[5] <= values[4])
                    && isBetween(instant, bounds.0, bounds.1, values)
            }
        }
    }
    
    /// Whether the instant lies after each of `lowers` and before each of `uppers`, a bound allowed where `true`.
    private func isBetween(_ instant: Int, _ lowers: [(Int, Bool)], _ uppers: [(Int, Bool)], _ values: [Int]) -> Bool {
        lowers.allSatisfy { $0.1 ? 2 * values[$0.0] <= instant : 2 * values[$0.0] < instant }
            && uppers.allSatisfy { $0.1 ? instant <= 2 * values[$0.0] : instant < 2 * values[$0.0] }
    }
    
    private static func exists(_ entity: String, ends: Bool = false) -> String {
        #"{"kind": "exists", "entity": "\#(entity)"\#(ends ? #", "ends": true"# : "")}"#
    }
    
    private static func move(_ place: String) -> String {
        #"{"kind": "location", "entity": "pl_ship", "place": "\#(place)"}"#
    }
    
    private static func frame(_ start: Int?, _ stop: Int?) -> StageFrame {
        StageFrame(start: start, stop: stop, origin: 0)
    }
    
    /// Whether the formula holds where node `n` lies at instant `values[n]`.
    private func isMet(_ formula: TimeFormula, _ values: [Int]) -> Bool {
        switch formula {
        case let .atom(.difference(from, to, most)):
            let distance = BigInteger(values[to] - values[from])
            
            return most.isStrict ? distance < most.value : distance <= most.value
            
        case .atom:
            return false
            
        case let .conjunction(children):
            return children.allSatisfy { isMet($0, values) }
            
        case let .disjunction(children):
            return children.contains { isMet($0, values) }
        }
    }
    
    /// Whether an instant lies in the window and in a closed stage of each group. The nodes lie on whole numbers, so
    /// the halves between them are checked too, and one before and one after all of them.
    private func isMeeting(
        _ lowers: [(Int, Bool)],
        _ uppers: [(Int, Bool)],
        _ groups: [[StageFrame]],
        _ values: [Int]
    ) -> Bool {
        (-1...7).contains { instant in
            let isAfter = lowers.allSatisfy { $0.1 ? 2 * values[$0.0] <= instant : 2 * values[$0.0] < instant }
            let isBefore = uppers.allSatisfy { $0.1 ? instant <= 2 * values[$0.0] : instant < 2 * values[$0.0] }
            
            return isAfter && isBefore && groups.allSatisfy { group in
                group.contains { frame in
                    let isStarted = frame.start.map { 2 * values[$0] <= instant } ?? true
                    let isStopped = frame.stop.map { 2 * values[$0] < instant } ?? false
                    
                    return isStarted && !isStopped
                }
            }
        }
    }
    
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
