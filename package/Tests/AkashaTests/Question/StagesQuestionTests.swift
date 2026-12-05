//
//  StagesQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Stages Question Tests")
struct StagesQuestionTests {
    // MARK: - Property
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each stage has its start, the stop it continues, its stops and its lived stretches")
    func answersStages() throws {
        // Given
        let records = QuestionFixture.world + [
            TimeFixture.event(
                "ev_return",
                TimeFixture.year(35) + #", "effects": [{"kind": "exists", "entity": "mara", "from": "ev_death"}]"#
            ),
            TimeFixture.event(
                "ev_sleep",
                TimeFixture.year(36) + #", "participants": [{"entity": "mara", "lived": {"day": 1}}]"#
            )
        ]
        let world = try fixture.world(records)
        let sut = StagesQuestion(try fixture.input(#"{"entity": "mara"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stages": [{"start": "ev_birth", "from": [], "stops": ["ev_death"], "lived": []},
                        {"start": "ev_return", "from": ["ev_death"], "stops": [], "lived": ["ev_sleep"]}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an entity with no exists effect has one stage whose start is not recorded")
    func answersWholeTime() throws {
        // Given
        let world = try fixture.world()
        let sut = StagesQuestion(try fixture.input(#"{"entity": "inn"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"{"stages": [{"start": null, "from": [], "stops": [], "lived": []}]}"#)
        #expect(answer == expected)
    }
    
    @Test("a stage started from several stops names them in ascending code point order, and a stop may go on twice")
    func answersMerge() throws {
        // Given
        let records = QuestionFixture.world + [
            TimeFixture.event("ev_north", TimeFixture.year(30) + #", "effects": [\#(Self.continues(["ev_death"]))]"#),
            TimeFixture.event("ev_south", TimeFixture.year(30) + #", "effects": [\#(Self.continues(["ev_death"]))]"#),
            TimeFixture.event("ev_north_end", TimeFixture.year(31) + #", "effects": [\#(Self.stops("ev_north"))]"#),
            TimeFixture.event("ev_south_end", TimeFixture.year(31) + #", "effects": [\#(Self.stops("ev_south"))]"#),
            TimeFixture.event(
                "ev_merge",
                TimeFixture.year(31) + #", "effects": [\#(Self.continues(["ev_south_end", "ev_north_end"]))]"#
            )
        ]
        let world = try fixture.world(records)
        let sut = StagesQuestion(try fixture.input(#"{"entity": "mara"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"stages": [{"start": "ev_birth", "from": [], "stops": ["ev_death"], "lived": []},
                        {"start": "ev_merge", "from": ["ev_north_end", "ev_south_end"], "stops": [], "lived": []},
                        {"start": "ev_north", "from": ["ev_death"], "stops": ["ev_north_end"], "lived": []},
                        {"start": "ev_south", "from": ["ev_death"], "stops": ["ev_south_end"], "lived": []}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("in a world with branches each stage names the branch each stop it is from is read in")
    func answersBranches() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "branch", "id": "br_a"}"#,
            #"{"type": "branch", "id": "br_b"}"#,
            TimeFixture.event("ev_birth", TimeFixture.year(1) + #", "effects": [\#(Self.born)]"#),
            TimeFixture.event(
                "ev_depart",
                TimeFixture.year(20) + #", "branches": ["br_a"], "effects": [\#(Self.stops("ev_birth"))]"#
            ),
            TimeFixture.event(
                "ev_arrive",
                TimeFixture.year(5) + #", "branches": ["br_b"], "effects": [\#(Self.continues(["ev_depart"]))]"#
            )
        ]
        let world = try fixture.world(records)
        let sut = StagesQuestion(try fixture.input(#"{"entity": "mara"}"#, in: world))
        
        // When
        let answer = try fixture.answer(of: sut, in: "br_b")
        
        // Then
        let expected = try fixture.expected(#"""
            {"stages": [{"start": "ev_arrive", "from": ["ev_depart"], "stops": [], "lived": [],
                         "from_branches": ["br_a"]},
                        {"start": "ev_birth", "from": [], "stops": [], "lived": [], "from_branches": []}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("after a split each stage knows only what its own line learned, and the merge knows what both did")
    func readsKnowingAndPlaceOverLine() throws {
        // Given
        let records = [
            TimeFixture.calendar,
            #"{"type": "entity", "id": "mara", "kind": "person"}"#,
            #"{"type": "entity", "id": "inn", "kind": "place"}"#,
            #"{"type": "entity", "id": "keep", "kind": "place"}"#,
            TimeFixture.event("ev_birth", TimeFixture.year(1) + #", "effects": [\#(Self.born)]"#),
            TimeFixture.event("ev_part", TimeFixture.year(10) + #", "effects": [\#(Self.stops("ev_birth"))]"#),
            TimeFixture.event("ev_north", TimeFixture.year(10) + #", "effects": [\#(Self.continues(["ev_part"]))]"#),
            TimeFixture.event("ev_south", TimeFixture.year(10) + #", "effects": [\#(Self.continues(["ev_part"]))]"#),
            TimeFixture.event("ev_secret", TimeFixture.year(11)),
            TimeFixture.event("ev_inn", Self.dayTwo(11) + #", "participants": [\#(Self.entry("ev_north", "inn"))]"#),
            TimeFixture.event("ev_keep", Self.dayTwo(11) + #", "participants": [\#(Self.entry("ev_south", "keep"))]"#),
            TimeFixture.event("ev_learn", TimeFixture.year(12) + #"""
                , "effects": [{"kind": "learns", "entity": "mara", "stage": "ev_north", "of": "ev_secret"}]
                """#),
            TimeFixture.event("ev_q", TimeFixture.year(14)),
            TimeFixture.event("ev_north_end", TimeFixture.year(15) + #", "effects": [\#(Self.stops("ev_north"))]"#),
            TimeFixture.event("ev_south_end", TimeFixture.year(15) + #", "effects": [\#(Self.stops("ev_south"))]"#),
            TimeFixture.event(
                "ev_merge",
                TimeFixture.year(16) + #", "effects": [\#(Self.continues(["ev_north_end", "ev_south_end"]))]"#
            ),
            TimeFixture.event("ev_r", TimeFixture.year(20))
        ]
        let world = try fixture.world(records)
        let input = #"""
            {"items": [
              {"label": "north", "proposition": {"knows": \#(Self.knowing("ev_north", at: "ev_q"))}},
              {"label": "south", "proposition": {"knows": \#(Self.knowing("ev_south", at: "ev_q"))}},
              {"label": "merge", "proposition": {"knows": \#(Self.knowing("ev_merge", at: "ev_r"))}},
              {"label": "either", "proposition": {"located": {"entity": "mara", "place": "inn", "at": "ev_inn"}}},
              {"label": "inn", "proposition":
                {"located": {"entity": "mara", "stage": "ev_north", "place": "inn", "at": "ev_inn"}}},
              {"label": "keep", "proposition":
                {"located": {"entity": "mara", "stage": "ev_south", "place": "keep", "at": "ev_keep"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "north", "truth": "true"}, {"label": "south", "truth": "undecided"},
                       {"label": "merge", "truth": "true"}, {"label": "either", "truth": "undecided"},
                       {"label": "inn", "truth": "true"}, {"label": "keep", "truth": "true"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an entity the world does not hold and an event in its place refuse")
    func refusesEntity() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let absent = sut.asked("stages", #"{"entity": "nobody"}"#, in: world)
        let event = sut.asked("stages", #"{"entity": "ev_birth"}"#, in: world)
        
        // Then
        #expect(absent == fixture.refusal([("/entity", .absent)]))
        #expect(event == fixture.refusal([("/entity", .mismatch)]))
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func continues(_ stops: [String]) -> String {
        let from = stops.map { #""\#($0)""# }.joined(separator: ", ")
        
        return #"{"kind": "exists", "entity": "mara", "from": [\#(from)]}"#
    }
    
    private static func stops(_ stage: String) -> String {
        #"{"kind": "exists", "entity": "mara", "ends": true, "stage": "\#(stage)"}"#
    }
    
    // Mara's stage begun by `stage` knowing the secret at `event`.
    private static func knowing(_ stage: String, at event: String) -> String {
        #"{"entity": "mara", "stage": "\#(stage)", "event": "ev_secret", "at": "\#(event)"}"#
    }
    
    private static func entry(_ stage: String, _ place: String) -> String {
        #"{"entity": "mara", "stage": "\#(stage)", "place": "\#(place)"}"#
    }
    
    // The `time` field placing an event at hour 0 of day 2 of a year.
    private static func dayTwo(_ year: Int) -> String {
        #""time": {"at": {"year": \#(year), "month": 1, "day": 2, "hour": 0}}"#
    }
}
