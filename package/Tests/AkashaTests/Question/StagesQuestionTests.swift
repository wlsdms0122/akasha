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
}
