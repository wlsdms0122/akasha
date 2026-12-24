//
//  OutOfWorldReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Which stages an entity out of world time may read, where one course settles it and where each history picks.
@Suite("Out Of World Reader Tests")
struct OutOfWorldReaderTests {
    // MARK: - Property
    private static let ren = #"{"type": "entity", "id": "ren", "kind": "person"}"#
    /// Ren is born on day 1, leaves on day 3 and is back from that leaving on day 5, and dies on day 9.
    private static let returner = [
        TimeFixture.calendar,
        ren,
        event("ev_born", day: 1),
        event("ev_leave", day: 3, #", "ends": true, "stage": "ev_born""#),
        event("ev_back", day: 5, #", "from": "ev_leave""#),
        event("ev_die", day: 9, #", "ends": true, "stage": "ev_back""#)
    ]
    /// Ren is born on day 1, leaves on days 3 and 7, is back from each on days 5 and 9, and dies on day 11, no stop
    /// saying which stage it ends.
    private static let wanderer = [
        TimeFixture.calendar,
        ren,
        event("ev_born", day: 1),
        event("ev_leave", day: 3, #", "ends": true"#),
        event("ev_back", day: 5, #", "from": "ev_leave""#),
        event("ev_leave_again", day: 7, #", "ends": true"#),
        event("ev_back_again", day: 9, #", "from": "ev_leave_again""#),
        event("ev_die", day: 11, #", "ends": true"#)
    ]
    /// Ren is born on day 1 and parts on day 3 into two, who die on days 7 and 9.
    private static let halves = [
        TimeFixture.calendar,
        ren,
        event("ev_born", day: 1),
        event("ev_part", day: 3, #", "ends": true, "stage": "ev_born""#),
        event("ev_a", day: 3, #", "from": "ev_part""#),
        event("ev_b", day: 3, #", "from": "ev_part""#),
        event("ev_a_dies", day: 7, #", "ends": true, "stage": "ev_a""#),
        event("ev_b_dies", day: 9, #", "ends": true, "stage": "ev_b""#)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("one line of stages is settled, two halves are not", arguments: [returner, wanderer, halves])
    func settlesOneCourse(world: [String]) throws {
        // Given
        let map = StageMap(canon: try fixture.canon(world), table: PointTable())
        let sut = OutOfWorldReader(stages: map.stages(meant: "ren", stage: nil, at: nil), map: map)
        
        // When
        let isSettled = sut.isSettled
        
        // Then
        #expect(isSettled == (world != Self.halves))
    }
    
    @Test("in one line the first stage is always continued, and another where a start is from its stop")
    func continuesFirstStageOfLine() throws {
        // Given
        let sut = StageMap(canon: try fixture.canon(Self.wanderer), table: PointTable())
        
        // When
        let first = sut.continued(Self.key("ev_born"))
        let last = sut.continued(Self.key("ev_back_again"))
        let back = sut.continuing(Self.key("ev_back"), Self.key("ev_born"))
        
        // Then
        #expect(first.isAlways)
        #expect(!last.isAlways)
        #expect(back.isAlways)
    }
    
    @Test("a stage continues every stage before it on its course through any number of starts, and no other half")
    func continuesStagesBeforeIt() throws {
        // Given
        let sut = StageMap(canon: try fixture.canon(Self.halves), table: PointTable())
        
        // When
        let first = sut.continuing(Self.key("ev_a"), Self.key("ev_born"))
        let back = sut.continuing(Self.key("ev_born"), Self.key("ev_a"))
        let half = sut.continuing(Self.key("ev_a"), Self.key("ev_b"))
        
        // Then
        #expect(first.isAlways)
        #expect(back.isNever)
        #expect(half.isNever)
    }
    
    @Test("only the first stage is read before every start")
    func readsFirstStageBeforeEveryStart() throws {
        // Given
        let map = StageMap(canon: try fixture.canon(Self.halves), table: PointTable())
        let sut = OutOfWorldReader(stages: map.stages(meant: "ren", stage: nil, at: nil), map: map)
        
        // When
        let read = sut.stages.filter { !sut.unstarted($0, at: 0).isNever }
        
        // Then
        #expect(read == [Self.key("ev_born")])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func key(_ start: String) -> StageKey {
        StageKey(entity: "ren", start: start)
    }
    
    /// An event of a day of month 1 of year 1 whose `exists` effect for Ren holds `fields`.
    private static func event(_ id: String, day: Int, _ fields: String = "") -> String {
        TimeFixture.event(id, #"\#(TimeFixture.day(day)), "effects": [{"kind": "exists", "entity": "ren"\#(fields)}]"#)
    }
}
