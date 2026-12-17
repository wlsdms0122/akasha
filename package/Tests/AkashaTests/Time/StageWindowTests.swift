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
    /// The cabin's existence on day 10 and its truth, with the ship docked where `place` says: a ship at a place that
    /// is gone is in it even while it takes part in an event elsewhere, as the time phase reads it before the checks.
    private static let docked: [(place: String, isVisiting: Bool, proposition: String, truth: Truth)] = [
        ("pl_harbor", false, cabin, .true),
        ("pl_harbor", false, #"{"not": \#(cabin)}"#, .false),
        ("pl_wharf", false, cabin, .false),
        ("pl_wharf", false, #"{"not": \#(cabin)}"#, .true),
        ("pl_wharf", true, #"{"not": \#(cabin)}"#, .true)
    ]
    private static let cabin = #"{"exists": {"entity": "pl_cabin", "at": {"at": {"year": 1, "month": 1, "day": 10}}}}"#
    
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
    
    @Test("a window lies before or after a personal point only where the point is read so")
    func keepsPointCondition() {
        // Given
        let sut = StageWindow(
            definitions: [],
            lowers: [(node: 0, isInclusive: true)],
            uppers: [(node: 1, isInclusive: true)]
        )
        let point = PersonalPoint(node: 2, origin: 3, condition: .never)
        
        // When
        let precedes = sut.precedes(point, isStrict: true)
        let follows = sut.follows(point, isStrict: true)
        
        // Then
        #expect(precedes.isNever)
        #expect(follows.isNever)
    }
    
    @Test("a window meets a stage of each group exactly where an instant of it lies in one", arguments: 0..<8)
    func meetsGroupsExactly(layout: Int) {
        // Given
        let (lowers, uppers, groups) = Self.layouts[layout]
        let sut = StageWindow(
            definitions: [],
            lowers: lowers.map { (node: $0.0, isInclusive: $0.1) },
            uppers: uppers.map { (node: $0.0, isInclusive: $0.1) }
        )
        
        // When
        let meeting = sut.meeting(each: groups)
        
        // Then
        let misread = (0..<(1 << 12)).filter { code in
            let values = (0..<6).map { (code >> (2 * $0)) & 3 }
            
            return isMet(meeting.formula, values) != isMeeting(lowers, uppers, groups, values)
        }
        #expect(misread.isEmpty)
    }
    
    @Test("a window meets a stretch of each group exactly where an instant of it lies in one", arguments: 0..<5)
    func meetsStretchesExactly(layout: Int) {
        // Given
        let (lowers, uppers, groups) = Self.stretches[layout]
        let sut = StageWindow(
            definitions: [],
            lowers: lowers.map { (node: $0.0, isInclusive: $0.1) },
            uppers: uppers.map { (node: $0.0, isInclusive: $0.1) }
        )
        
        // When
        let meeting = sut.meeting(stretches: groups.map { $0.map(Self.stretch) })
        
        // Then
        let misread = (0..<(1 << 12)).filter { code in
            let values = (0..<6).map { (code >> (2 * $0)) & 3 }
            
            return isMet(meeting.formula, values) != isMeeting(lowers, uppers, groups, values)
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
    
    // MARK: - Public
    // MARK: - Private
    private typealias Stretch = (lower: (Int, Bool)?, upper: (Int, Bool)?, isConditional: Bool)
    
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
        (-1...7).contains { instant in
            isBetween(instant, lowers, uppers, values) && groups.allSatisfy { group in
                group.contains { stretch in
                    let bounds = (stretch.lower.map { [$0] } ?? [], stretch.upper.map { [$0] } ?? [])
                    
                    return (!stretch.isConditional || values[5] <= values[4])
                        && isBetween(instant, bounds.0, bounds.1, values)
                }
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
            let distance = values[to] - values[from]
            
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
