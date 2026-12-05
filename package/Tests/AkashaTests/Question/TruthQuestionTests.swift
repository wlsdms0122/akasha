//
//  TruthQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Truth Question Tests")
struct TruthQuestionTests {
    // MARK: - Property
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each item is answered with its truth in the order asked, or not-in-canon where it names no record")
    func answersItems() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"items": [{"label": "alive", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}},
                       {"label": "ten", "proposition": {"age": {"entity": "mara", "value": 10, "at": "ev_feast"}}},
                       {"label": "nobody", "proposition": {"exists": {"entity": "nobody", "at": "ev_feast"}}},
                       {"label": "kind", "proposition": {"exists": {"entity": "ev_birth", "at": "ev_feast"}}},
                       {"label": "late", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_birth"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "alive", "truth": "true"}, {"label": "ten", "truth": "true"},
                       {"label": "nobody", "truth": "not-in-canon"}, {"label": "kind", "truth": "not-in-canon"},
                       {"label": "late", "truth": "false"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an item is true over marks only where it holds wherever the marks may lie")
    func answersMarks() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"marks": {"scene": {"time": {"at": {"year": 11}}},
                       "later": {"time": {"after": {"mark": "scene"}, "offset": {"year": 1}}}},
             "items": [{"label": "after birth", "proposition": {"precedes": {"a": "ev_birth", "b": "ev_feast"}}},
                       {"label": "alive", "proposition": {"exists": {"entity": "mara", "at": {"mark": "later"}}}},
                       {"label": "at the feast", "proposition": {"when": {"point": {"mark": "scene"},
                        "time": {"after": "ev_feast"}}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "after birth", "truth": "true"}, {"label": "alive", "truth": "true"},
                       {"label": "at the feast", "truth": "open"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("over a part an item is true or false where the part decides it, and undecided otherwise, never open")
    func answersOverPart() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"marks": {"scene": {"time": {"at": {"year": 11}}}},
             "part": ["ev_birth", "ev_feast"],
             "items": [{"label": "after birth", "proposition": {"precedes": {"a": "ev_birth", "b": "ev_feast"}}},
                       {"label": "late", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_birth"}}},
                       {"label": "before death", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_death"}}},
                       {"label": "at the feast", "proposition": {"when": {"point": {"mark": "scene"},
                        "time": {"after": "ev_feast"}}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "after birth", "truth": "true"}, {"label": "late", "truth": "false"},
                       {"label": "before death", "truth": "undecided"},
                       {"label": "at the feast", "truth": "undecided"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a part naming an id the world does not hold, or a value that is no id, refuses")
    func refusesPart() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"part": ["nobody", 3],
             "items": [{"label": "a", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == fixture.refusal([("/part/0", .absent), ("/part/1", .form)]))
    }
    
    @Test("marks no history can place refuse with one reason at marks")
    func refusesUnplacedMarks() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"marks": {"scene": {"time": [{"at": {"year": 2}}, {"at": {"year": 3}}]}},
             "items": [{"label": "a", "proposition": {"exists": {"entity": "mara", "at": {"mark": "scene"}}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == fixture.refusal([("/marks", .time)]))
    }
    
    @Test("an item or a mark not of its form refuses, and ids in items are not looked up")
    func refusesItems() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"marks": {"Scene": {"time": {"at": {"year": 2}}},
                       "dawn": {"time": {"at": {"year": 2}}, "occurrence_of": "mara"}},
             "items": [{"proposition": {"exists": {"entity": "nobody", "at": {"mark": "dusk"}}}},
                       {"label": "b", "proposition": {"exists": {"entity": "mara"}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == fixture.refusal([
            ("/items/0/label", .missing),
            ("/items/0/proposition/exists/at", .form),
            ("/items/1/proposition/exists/at", .missing),
            ("/marks/Scene", .form),
            ("/marks/dawn/occurrence_of", .mismatch)
        ]))
    }
    
    // MARK: - Public
    // MARK: - Private
}
