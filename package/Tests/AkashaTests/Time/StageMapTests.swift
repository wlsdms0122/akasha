//
//  StageMapTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The ages over a window of a stage with lived stretches, against an enumeration of the histories, and the lines of
/// readings in a course.
@Suite("Stage Map Tests")
struct StageMapTests {
    // MARK: - Property
    /// A stretch as the records place it, in ticks: its start, its length and the length lived, each of which a
    /// history may lengthen by less than one tick.
    private typealias Stretch = (start: Int, length: Int, lived: Int)
    
    /// Years of 10 months of 100 ticks, so ages are counted in 1000 ticks and a month starts every 100.
    private static let calendar = #"""
        {"type": "calendar", "id": "cal",
         "units": [{"name": "year"}, {"name": "month", "per": 10}, {"name": "tick", "per": 100, "first": 0}]}
        """#
    /// The windows asked over, months and years, as the `at` of a time and the ticks from and to which they reach.
    private static let windows = [(1, 3), (2, 2), (2, 4), (2, 6), (3, 1), (3, 6)].map { year, month in
        (at: #"{"at": {"year": \#(year), "month": \#(month)}}"#, from: 1000 * year + 100 * month - 1100)
    }.map { (at: $0.at, from: $0.from, to: $0.from + 100) } + (1...3).map { year in
        (at: #"{"at": {"year": \#(year)}}"#, from: 1000 * year - 1000, to: 1000 * year)
    }
    /// The parts of a tick a history may add to a recorded start or length.
    private static let parts = [0, 0.3, 0.6, 0.9]
    
    /// Mara is born on day 1; in br_b she leaves on day 9 of month 2, and in br_a a stage of her starts on day 3 from
    /// that leaving; in br_a a stop on day 30 may end either stage, and a stage starts on day 31 from it.
    private static let course = [
        TimeFixture.calendar,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        TimeFixture.event("ev_born", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
        TimeFixture.event(
            "ev_leave",
            #""branches": ["br_b"], "time": {"at": {"year": 1, "month": 2, "day": 9}}, "effects": "#
                + #"[\#(Self.exists(#""ends": true"#))]"#
        ),
        TimeFixture.event(
            "ev_back",
            #""branches": ["br_a"], \#(TimeFixture.day(3)), "effects": [\#(Self.exists(#""from": "ev_leave""#))]"#
        ),
        TimeFixture.event(
            "ev_go",
            #""branches": ["br_a"], \#(TimeFixture.day(30)), "effects": [\#(Self.exists(#""ends": true"#))]"#
        ),
        TimeFixture.event(
            "ev_next",
            #""branches": ["br_a"], \#(TimeFixture.day(31)), "effects": [\#(Self.exists(#""from": "ev_go""#))]"#
        )
    ]
    
    /// Mara is born on day 1 and leaves and comes back five times, every leaving naming no stage.
    private static let roundTrips = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        TimeFixture.event("ev_born", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#)
    ] + (1...5).flatMap { trip in
        [
            TimeFixture.event(
                "ev_gone\(trip)",
                #"\#(TimeFixture.day(2 * trip)), "effects": [\#(Self.exists(#""ends": true"#))]"#
            ),
            TimeFixture.event(
                "ev_back\(trip)",
                #"\#(TimeFixture.day(2 * trip + 1)), "effects": [\#(Self.exists(#""from": "ev_gone\#(trip)""#))]"#
            )
        ]
    }
    
    /// The two stops of one event, and whether Mara lives after it, none where no history holds them.
    private static let dying: [(stops: [String], lives: Truth?)] = [
        (stops: [#""stage": "ev_a", "ends": true"#, #""stage": "ev_b", "ends": true"#], lives: .false),
        (stops: [#""ends": true"#, #""ends": true"#], lives: .false),
        (stops: [#""stage": "ev_a", "ends": true"#, #""stage": "ev_a", "ends": true"#], lives: nil)
    ]
    
    /// Mara is born on day 1 and parts on day 2 into two, who both die in one event on day 9, which `stops` holds.
    private static func halves(dying stops: [String]) -> [String] {
        [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            TimeFixture.event("ev_born", #"\#(TimeFixture.day(1)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
            TimeFixture.event("ev_part", #"\#(TimeFixture.day(2)), "effects": [\#(exists(#""ends": true"#))]"#),
            TimeFixture.event("ev_a", #"\#(TimeFixture.day(3)), "effects": [\#(exists(#""from": "ev_part""#))]"#),
            TimeFixture.event("ev_b", #"\#(TimeFixture.day(3)), "effects": [\#(exists(#""from": "ev_part""#))]"#),
            TimeFixture.event(
                "ev_die",
                #"\#(TimeFixture.day(9)), "effects": [\#(stops.map(exists).joined(separator: ", "))]"#
            )
        ]
    }
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("ages over a window around one lived stretch with a length are read as the histories give them")
    func readsAgesAroundStretch() throws {
        // Given
        let stretches: [Stretch] = [(start: 1300, length: 300, lived: 2000)]
        let sut = TimePhase(canon: try fixture.canon(records(stretches))).supervaluation()
        
        // When
        let read = try truths(of: sut)
        
        // Then
        #expect(read == enumerated(stretches))
    }
    
    @Test("ages over a window around one lived stretch that may have no length are read as the histories give them")
    func readsAgesAroundJump() throws {
        // Given
        let stretches: [Stretch] = [(start: 1500, length: 0, lived: 1000)]
        let sut = TimePhase(canon: try fixture.canon(records(stretches))).supervaluation()
        
        // When
        let read = try truths(of: sut)
        
        // Then
        #expect(read == enumerated(stretches))
    }
    
    @Test("ages over a window around two lived stretches, one of no length, are read as the histories give them")
    func readsAgesAroundTwoStretches() throws {
        // Given
        let stretches: [Stretch] = [(start: 1200, length: 200, lived: 1500), (start: 2000, length: 0, lived: 700)]
        let sut = TimePhase(canon: try fixture.canon(records(stretches))).supervaluation()
        
        // When
        let read = try truths(of: sut)
        
        // Then
        #expect(read == enumerated(stretches))
    }
    
    @Test("an age at a point inside a lived stretch leaves the course free between the instants of a union window")
    func readsPointBetweenWindowInstants() throws {
        // Given
        let stretches: [Stretch] = [(start: 1300, length: 300, lived: 2000)]
        let point = TimeFixture.event(
            "ev_x",
            #""time": {"at": {"year": 2, "month": 5, "tick": 50}}, "duration": {"tick": 0}"#
        )
        let age = TimeFixture.statement("st_x", #"{"age": {"entity": "wood", "value": 2, "at": "ev_x"}}"#)
        let sut = TimePhase(canon: try fixture.canon(records(stretches) + [point, age])).supervaluation()
        
        // When
        let between = sut.truth(of: try fixture.proposition(
            #"{"not": {"age": {"entity": "wood", "value": 2, "at": {"at": {"tick": 0}}}}}"#
        ))
        let through = sut.truth(of: try fixture.proposition(
            #"{"not": {"age": {"entity": "wood", "value": 2, "at": {"at": {"tick": 50}}}}}"#
        ))
        
        // Then
        #expect(between == .open)
        #expect(through == .false)
    }
    
    @Test("a window out of a stage with lived stretches is read from its origin alone, one in it over its course")
    func readsWindowOutOfStageFromOrigin() throws {
        // Given
        let canon = try fixture.canon(records([(start: 1300, length: 300, lived: 2000)]))
        let table = PointTable()
        let sut = StageMap(canon: canon, table: table)
        let key = StageKey(entity: "wood", start: "ev_birth")
        let frame = try #require(sut.frames[key])
        let window = StageWindow(
            definitions: [],
            lowers: [(node: table.makeNode(), isInclusive: true)],
            uppers: [(node: table.makeNode(), isInclusive: true)]
        )
        let reader = TimeFormReader(table: table, frames: [:], reference: nil)
        let whole = PersonalStretch(start: (readings: [nil], absent: .never), ends: [])
        
        // When
        let read = [window, window.within(frame)].map { window in
            sut.misses(window, in: key, whole, reader: reader)
        }
        
        // Then
        #expect(read[0].count == 1)
        #expect(read[1].count > 1)
    }
    
    @Test("a reading continuing a stop that may end either of two stages has a line for each, where it is picked")
    func givesLinePerStopPick() throws {
        // Given
        let canon = try fixture.canon(Self.course)
        let sut = StageMap(canon: canon, table: PointTable()).reading(in: "br_a")
        let pick = try #require(sut.pick(of: StageStop(event: "ev_go", effect: 0, branch: "br_a")))
        let stages = ["ev_born", "ev_back", "ev_next"].map { StageKey(entity: "mara", start: $0) }
        
        // When
        let lines = try #require(sut.lines(of: stages[2]))
        
        // Then
        #expect(lines.count == 2)
        let first = lines.first { $0.stages == ["br_a": [stages[0], stages[2]]] }
        let back = lines.first { $0.stages == ["br_a": [stages[1], stages[2]], "br_b": [stages[0]]] }
        #expect(first?.condition.atoms == pick.picking(stages[0]))
        #expect(back?.condition.atoms == pick.picking(stages[1]))
    }
    
    @Test("a course whose stops may each end any of its stages has one line for every reading, whatever is picked")
    func givesCourseLineWhereStopsAreOpen() throws {
        // Given
        let canon = try fixture.canon(Self.roundTrips)
        let sut = StageMap(canon: canon, table: PointTable())
        let stages = ["ev_born"] + (1...5).map { "ev_back\($0)" }
        let keys = Set(stages.map { StageKey(entity: "mara", start: $0) })
        
        // When
        let lines = keys.map { sut.lines(of: $0) }
        
        // Then
        for read in lines {
            #expect(read?.count == 1)
            #expect(read?.first?.condition.isAlways == true)
            #expect(read?.first?.stages == [nil: keys])
        }
    }
    
    @Test("each stop of one event is read apart: the stage it names, or one no other stop there names")
    func readsStopsOfOneEventApart() throws {
        // Given
        let canon = try fixture.canon(Self.halves(dying: [#""ends": true, "stage": "ev_b""#, #""ends": true"#]))
        let sut = StageMap(canon: canon, table: PointTable())
        
        // When
        let stops = sut.stops(of: "mara", at: "ev_die")
        let ended = stops.map { sut.stages(endedBy: $0).map(\.start) }
        let isFixed = sut.fixesStage(of: "mara", at: "ev_die")
        let meant = sut.stages(meant: "mara", stage: nil, at: "ev_die").map(\.start)
        
        // Then
        #expect(stops == [0, 1].map { StageStop(event: "ev_die", effect: $0, branch: nil) })
        #expect(ended == [["ev_b"], ["ev_a"]])
        #expect(!isFixed)
        #expect(meant == ["ev_born", "ev_a", "ev_b"])
    }
    
    @Test("two stops of one event end two stages, whatever they name, and never one", arguments: Self.dying)
    func endsStageForEachStop(stops: [String], lives: Truth?) throws {
        // Given
        let later = TimeFixture.event("ev_ask", TimeFixture.day(12))
        let sut = TimePhase(canon: try fixture.canon(Self.halves(dying: stops) + [later]))
        
        // When
        let proposition = try fixture.proposition(#"{"exists": {"entity": "mara", "at": "ev_ask"}}"#)
        let truth = (try? sut.history()).map { _ in sut.supervaluation().truth(of: proposition) }
        
        // Then
        #expect(truth == lives)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func exists(_ change: String) -> String {
        #"{"kind": "exists", "entity": "mara", \#(change)}"#
    }
    
    /// The calendar, the woodcutter born at instant 0 and each stretch, an event at a month's start that he sits
    /// through.
    private func records(_ stretches: [Stretch]) -> [String] {
        let born = TimeFixture.event(
            "ev_birth",
            #""time": {"at": {"year": 1, "month": 1, "tick": 0}}, "duration": {"tick": 0}, "effects": "#
                + #"[{"kind": "exists", "entity": "wood"}]"#
        )
        let events = stretches.enumerated().map { index, stretch in
            TimeFixture.event(
                "ev_stretch_\(index)",
                #""time": {"at": {"year": \#(stretch.start / 1000 + 1), "month": \#(stretch.start % 1000 / 100 + 1), "#
                    + #""tick": 0}}, "duration": {"tick": \#(stretch.length)}, "#
                    + #""participants": [{"entity": "wood", "lived": {"tick": \#(stretch.lived)}}]"#
            )
        }
        
        return [Self.calendar, #"{"type": "entity", "id": "wood", "kind": "person"}"#, born] + events
    }
    
    /// By window and age, the truth of the age at some instant of the window and of the age at none.
    private func truths(of sut: Supervaluation) throws -> [String: [Truth]] {
        var truths: [String: [Truth]] = [:]
        for window in Self.windows {
            for value in 0...3 {
                let age = #"{"age": {"entity": "wood", "value": \#(value), "at": \#(window.at)}}"#
                truths["\(window.at) \(value)"] = [
                    sut.truth(of: try fixture.proposition(age)),
                    sut.truth(of: try fixture.proposition(#"{"not": \#(age)}"#))
                ]
            }
        }
        
        return truths
    }
    
    /// `truths(of:)` by hand, over histories that add each of `parts` to the birth and to each start, length and
    /// length lived. Over each part of the stage outside the stretches the age at an instant is fixed; inside a
    /// stretch a course may give any personal time between those at its ends, and gives none in the age's granule
    /// where some split leaves the course before it below the granule and from it on above it, which a split at a
    /// bound of the window or the stretch does wherever any split does.
    private func enumerated(_ stretches: [Stretch]) -> [String: [Truth]] {
        let count = 1 + 3 * stretches.count
        var histories: [[Double]] = [[]]
        for _ in 0..<count {
            histories = histories.flatMap { history in Self.parts.map { history + [$0] } }
        }
        var truths: [String: [Truth]] = [:]
        for window in Self.windows {
            for value in 0...3 {
                var meets = false
                var misses = false
                for parts in histories {
                    let read = reading(of: stretches, adding: parts, window: window, value: value)
                    meets = meets || read.meets
                    misses = misses || read.misses
                }
                let meeting: Truth = meets ? (misses ? .open : .true) : .false
                let missing: Truth = misses ? (meets ? .open : .true) : .false
                truths["\(window.at) \(value)"] = [meeting, missing]
            }
        }
        
        return truths
    }
    
    /// Whether some course of the history gives the age at an instant of the window, and whether some gives it at
    /// none. A stretch of no length holds its one instant in the parts before and after it, each with its own
    /// personal time there.
    private func reading(
        of stretches: [Stretch],
        adding parts: [Double],
        window: (at: String, from: Int, to: Int),
        value: Int
    ) -> (meets: Bool, misses: Bool) {
        let low = Double(window.from)
        let high = Double(window.to)
        let least = Double(1000 * value)
        let most = least + 1000
        var origin = parts[0]
        var end = parts[0]
        var meets = false
        var misses = true
        for (index, stretch) in stretches.enumerated() {
            let start = Double(stretch.start) + parts[1 + 3 * index]
            let stop = start + Double(stretch.length) + parts[2 + 3 * index]
            let lived = Double(stretch.lived) + parts[3 + 3 * index]
            let first = Self.meets(from: end, to: start, origin: origin, low: low, high: high, least: least, most: most)
            meets = meets || first
            misses = misses && !first
            let entered = start - origin
            origin += stop - start - lived
            let left = stop - origin
            let isInside = max(low, start) < min(high, stop)
            meets = meets || isInside && max(entered, least) < most && max(entered, least) <= left
            let splits = [start, stop, low, high].filter { $0 >= start && $0 <= stop }
            misses = misses && splits.contains { split in
                (max(low, start) >= min(high, split) || entered < least) && (max(low, split) >= min(high, stop)
                    || left >= most)
            }
            end = stop
        }
        let last = Self.meets(from: end, to: .infinity, origin: origin, low: low, high: high, least: least, most: most)
        
        return (meets: meets || last, misses: misses && !last)
    }
    
    /// Whether an instant from `from` to `to`, both included, of the window from `low` up to `high` has a personal
    /// time from `origin` from `least` up to `most`.
    private static func meets(
        from: Double,
        to: Double,
        origin: Double,
        low: Double,
        high: Double,
        least: Double,
        most: Double
    ) -> Bool {
        let first = max(low, from, least + origin)
        
        return first < high && first <= to && first < most + origin
    }
}
