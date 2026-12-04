//
//  QuestionAskerTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Question Asker Tests")
struct QuestionAskerTests {
    // MARK: - Property
    // Mara dies at the start of year 30 in `h0` alone, and the feast at the start of year 50 holds in both branches.
    private static let branched = [
        TimeFixture.calendar,
        #"{"type": "branch", "id": "h0"}"#,
        #"{"type": "branch", "id": "h1"}"#,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        TimeFixture.event("ev_birth", TimeFixture.year(1) + #", "effects": [{"kind": "exists", "entity": "mara"}]"#),
        TimeFixture.event(
            "ev_death",
            TimeFixture.year(30)
                + #", "branches": ["h0"], "effects": [{"kind": "exists", "entity": "mara", "ends": true}]"#
        ),
        TimeFixture.event("ev_feast", TimeFixture.year(50))
    ]
    private static let alive = #"""
        "items": [{"label": "alive", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}}]
        """#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a question without branch is answered in each branch, ordered by branch")
    func answersEachBranch() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world(Self.branched))
        let writer = JSONWriter(form: .compact)
        
        // When
        let truth = writer.write(try sut.answer("truth", input: Array("{\(Self.alive)}".utf8)))
        let stages = writer.write(try sut.answer("stages", input: Array(#"{"entity": "mara"}"#.utf8)))
        
        // Then
        #expect(truth == (try fixture.expected(#"""
            {"branches": [{"branch": "h0", "items": [{"label": "alive", "truth": "false"}]},
                          {"branch": "h1", "items": [{"label": "alive", "truth": "true"}]}]}
            """#)))
        #expect(stages == (try fixture.expected(#"""
            {"branches": [{"branch": "h0", "stages": [{"start": "ev_birth", "from": null, "from_branch": null,
                                                       "stops": ["ev_death"], "lived": []}]},
                          {"branch": "h1", "stages": [{"start": "ev_birth", "from": null, "from_branch": null,
                                                       "stops": [], "lived": []}]}]}
            """#)))
    }
    
    @Test("a question with branch is answered in that branch, and one reading the world clock once")
    func answersOneBranch() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world(Self.branched))
        let writer = JSONWriter(form: .compact)
        
        // When
        let truth = writer.write(try sut.answer("truth", input: Array(#"{"branch": "h1", \#(Self.alive)}"#.utf8)))
        let order = writer.write(try sut.answer("order", input: Array(#"{"a": "ev_birth", "b": "ev_feast"}"#.utf8)))
        
        // Then
        #expect(truth == (try fixture.expected(#"{"items": [{"label": "alive", "truth": "true"}]}"#)))
        #expect(order == (try fixture.expected(#"{"order": "before"}"#)))
    }
    
    @Test("a branch the world does not hold refuses, and branch is extra in a world without branches")
    func refusesBranch() throws {
        // Given
        let branched = try fixture.world(Self.branched)
        let world = try fixture.world()
        let sut = fixture
        
        // When
        let absent = sut.asked("stages", #"{"entity": "mara", "branch": "h9"}"#, in: branched)
        let mismatch = sut.asked("stages", #"{"entity": "mara", "branch": "ev_feast"}"#, in: branched)
        let extra = sut.asked("stages", #"{"entity": "mara", "branch": "h0"}"#, in: world)
        
        // Then
        #expect(absent == fixture.refusal([("/branch", .absent)]))
        #expect(mismatch == fixture.refusal([("/branch", .mismatch)]))
        #expect(extra == fixture.refusal([("/branch", .extra)]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
