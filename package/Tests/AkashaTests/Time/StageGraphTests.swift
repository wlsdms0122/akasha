//
//  StageGraphTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The lines of the readings of stages that split and merge, each with the stop choices that give it.
@Suite("Stage Graph Tests")
struct StageGraphTests {
    // MARK: - Property
    private static let born = StageKey(entity: "tova", start: "ev_born")
    private static let half = StageKey(entity: "tova", start: "ev_a")
    private static let other = StageKey(entity: "tova", start: "ev_b")
    private static let later = StageKey(entity: "tova", start: "ev_c")
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reading whose line differs by the stop choice has one line for each choice")
    func givesLinePerStopChoice() throws {
        // Given
        let sut = stageGraph()
        
        // When
        let lines = try #require(sut.lines[nil]?[Self.later])
        
        // Then
        #expect(lines.count == 2)
        for stage in [Self.half, Self.other] {
            let found = lines.first { $0.stages[nil]?.contains(stage) == true }
            #expect(found?.stages[nil] == [Self.born, stage, Self.later])
            #expect(found?.choices == [["ev_gone": stage]])
        }
    }
    
    @Test("a reading whose line every choice gives has that line alone, with every choice")
    func givesOneLineWhereChoicesAgree() throws {
        // Given
        let sut = stageGraph()
        
        // When
        let lines = try #require(sut.lines[nil]?[Self.born])
        
        // Then
        #expect(lines.count == 1)
        #expect(lines.first?.stages[nil] == [Self.born, Self.half, Self.other, Self.later])
        #expect(lines.first?.choices == [["ev_gone": Self.half], ["ev_gone": Self.other]])
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Tova is born, parts into halves a and b, one of which stops in `ev_gone`, and c starts from that stop.
    private func stageGraph() -> StageGraph {
        StageGraph(
            stages: [Self.born, Self.half, Self.other, Self.later],
            branches: [nil],
            froms: [Self.half: ["ev_part"], Self.other: ["ev_part"], Self.later: ["ev_gone"]],
            candidates: ["ev_part": [Self.born], "ev_gone": [Self.half, Self.other]],
            holders: ["ev_born": [nil], "ev_part": [nil], "ev_a": [nil], "ev_b": [nil], "ev_gone": [nil], "ev_c": [nil]]
        )
    }
}
