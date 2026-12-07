//
//  ViewMarksTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("View Marks Tests")
struct ViewMarksTests {
    // MARK: - Property
    /// A scene in the hour Mara's feast begins.
    private static let scene = #""marks": {"scene": {"time": {"at": {"year": 11, "month": 2, "day": 1, "hour": 0}}}}"#
    /// Marks that lie in two years at once, so no history holds them.
    private static let never = #""marks": {"never": {"time": [{"at": {"year": 2}}, {"at": {"year": 3}}]}}"#
    
    private let fixture = QuestionFixture()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a question other than truth is asked at a mark's point")
    func asksAtMark() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world())
        
        // When
        let answer = asked(sut, "age", #"{\#(Self.scene), "entity": "mara", "at": {"mark": "scene"}}"#)
        
        // Then
        #expect(answer == (try fixture.expected(#"{"ages": {"least": 10, "most": 10}}"#)))
    }
    
    @Test("a list of the world's entries holds no mark's event, even where its select picks the mark")
    func listsNoMark() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world())
        
        // When
        let answer = asked(sut, "timeline", #"{\#(Self.scene), "select": {"during": {"at": {"year": 11}}}}"#)
        
        // Then
        let feast = #"{"year": 11, "month": 2, "day": 1, "hour": 0}"#
        let expected = try fixture.expected(#"""
            {"events": [{"id": "ev_feast", "range": {"earliest": \#(feast), "latest": \#(feast)}, "picked": "true"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("marks that leave no history refuse a question that reads only records, at /marks")
    func refusesUnplaced() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world())
        
        // When
        let answer = asked(sut, "find", #"{\#(Self.never), "text": "ev_"}"#)
        
        // Then
        let expected = try fixture.expected(#"""
            {"refused": {"phase": "question", "reasons": [{"field": "/marks", "problem": "time"}]}}
            """#)
        #expect(answer == expected)
    }
    
    @Test("marks that leave no history do not refuse an input with another value at fault")
    func refusesOtherFirst() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world())
        
        // When
        let answer = asked(sut, "find", #"{\#(Self.never)}"#)
        
        // Then
        let expected = try fixture.expected(#"""
            {"refused": {"phase": "question", "reasons": [{"field": "/text", "problem": "missing"}]}}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an anchor naming no mark is not of its form, with marks or without")
    func refusesUnknownMark() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world())
        
        // When
        let answers = (
            marked: asked(sut, "between", #"{\#(Self.scene), "from": {"mark": "nowhere"}, "to": "ev_feast"}"#),
            unmarked: asked(sut, "between", #"{"from": {"mark": "scene"}, "to": "ev_feast"}"#)
        )
        
        // Then
        let expected = try fixture.expected(#"""
            {"refused": {"phase": "question", "reasons": [{"field": "/from", "problem": "form"}]}}
            """#)
        #expect(answers.marked == expected)
        #expect(answers.unmarked == expected)
    }
    
    @Test("a question asked with marks reads the histories, whatever its row")
    func readsHistoriesWithMarks() throws {
        // Given
        let sut = QuestionAsker(world: try fixture.world())
        let marked = #"{\#(Self.scene), "text": "ev_"}"#
        let unmarked = #"{"text": "ev_"}"#
        
        // When
        let reads = (
            marked: try sut.asked("find", input: Array(marked.utf8)).readsHistories,
            unmarked: try sut.asked("find", input: Array(unmarked.utf8)).readsHistories
        )
        
        // Then
        #expect(reads.marked)
        #expect(!reads.unmarked)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// What `sut` answers or refuses, in the compact form.
    private func asked(_ sut: QuestionAsker, _ name: String, _ input: String) -> String {
        do {
            return writer.write(try sut.answer(name, input: Array(input.utf8)))
        } catch let refusal as QuestionRefusal {
            return writer.write(refusal.json)
        } catch {
            return error.localizedDescription
        }
    }
}
