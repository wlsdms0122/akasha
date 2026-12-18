//
//  StageGraphTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The lines of the readings of stages that split and merge, one for each set of stop choices that gives it.
@Suite("Stage Graph Tests")
struct StageGraphTests {
    // MARK: - Property
    private static let born = StageKey(entity: "tova", start: "ev_born")
    private static let half = StageKey(entity: "tova", start: "ev_a")
    private static let other = StageKey(entity: "tova", start: "ev_b")
    private static let later = StageKey(entity: "tova", start: "ev_c")
    /// The stop in `ev_gone` belongs to half a or b; `ev_c` starts from it.
    private static let pick = StagePick(stages: [half, other], node: 9)
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a reading whose line differs by the stop picked has one line for each pick, under that pick")
    func givesLinePerStopPick() throws {
        // Given
        let sut = stageGraph()
        
        // When
        let lines = try #require(sut.lines[nil]?[Self.later])
        
        // Then
        #expect(lines.count == 2)
        for stage in [Self.half, Self.other] {
            let found = lines.first { $0.stages[nil]?.contains(stage) == true }
            #expect(found?.stages[nil] == [Self.born, stage, Self.later])
            #expect(found.map { atoms(of: $0.condition) } == Self.pick.picking(stage))
        }
    }
    
    @Test("a reading whose line every pick gives has that line alone, with no condition")
    func givesOneLineWherePicksAgree() throws {
        // Given
        let sut = stageGraph()
        
        // When
        let lines = try #require(sut.lines[nil]?[Self.born])
        
        // Then
        #expect(lines.count == 1)
        #expect(lines.first?.stages[nil] == [Self.born, Self.half, Self.other, Self.later])
        #expect(lines.first?.condition.isAlways == true)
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
            picks: ["ev_gone": Self.pick],
            holders: ["ev_born": [nil], "ev_part": [nil], "ev_a": [nil], "ev_b": [nil], "ev_gone": [nil], "ev_c": [nil]]
        )
    }
    
    /// The atoms of a conjunction of atoms; none for any other formula.
    private func atoms(of formula: TimeFormula) -> [TimeAtom] {
        guard case let .conjunction(children) = formula else { return [] }
        
        return children.compactMap { child in
            guard case let .atom(atom) = child else { return nil }
            
            return atom
        }
    }
}
