//
//  StageCoverTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The cover of a span by a place's stages: met by a placement exactly where every instant of the span lies in a
/// stage, checked over every placement of the nodes on four instants.
@Suite("Stage Cover Tests")
struct StageCoverTests {
    // MARK: - Property
    /// The stages of each check, on nodes 0 to 3, and the intervals on the nodes after.
    private static let layouts: [(frames: [StageFrame], intervals: [StayInterval])] = [
        ([frame(0, 1), frame(2, 3)], [interval(4, 5)]),
        ([frame(nil, 0), frame(1, nil)], [interval(2, 3)]),
        ([frame(0, 1), frame(2, 3)], [interval(4, 5), interval(6, 7)]),
        ([frame(0, 1), frame(2, nil), frame(nil, 3)], [interval(4, 5)])
    ]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("the stages are met exactly where they hold every instant the intervals share", arguments: 0..<4)
    func coversExactly(layout: Int) {
        // Given
        let (frames, intervals) = Self.layouts[layout]
        let sut = StageCover(frames: frames)
        let nodes = 4 + 2 * intervals.count
        
        // When
        let constraints = sut.constraints(over: intervals)
        
        // Then
        let misread = (0..<(1 << (2 * nodes))).filter { code in
            let values = (0..<nodes).map { (code >> (2 * $0)) & 3 }
            guard let covered = isCovered(frames, intervals, values) else { return false }
            
            return constraints.allSatisfy { isMet($0.formula, values) } != covered
        }
        #expect(misread.isEmpty)
    }
    
    @Test("one stage gives its holding of the span")
    func readsOneStageAsHolding() {
        // Given
        let sut = StageCover(frames: [Self.frame(0, 1)])
        
        // When
        let constraints = sut.constraints(over: [Self.interval(2, 3)])
        
        // Then
        #expect(constraints.count == 1)
        #expect(constraints.first?.formula.atoms == [
            .difference(from: 2, to: 0, most: Bound(0)),
            .difference(from: 1, to: 3, most: Bound(0))
        ])
    }
    
    @Test("a stage that holds every instant leaves no constraint")
    func leavesTimelessStageFree() {
        // Given
        let sut = StageCover(frames: [Self.frame(0, 1), Self.frame(nil, nil)])
        
        // When
        let constraints = sut.constraints(over: [Self.interval(2, 3)])
        
        // Then
        #expect(constraints.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func frame(_ start: Int?, _ stop: Int?) -> StageFrame {
        StageFrame(start: start, stop: stop, origin: 0)
    }
    
    private static func interval(_ from: Int, _ to: Int) -> StayInterval {
        StayInterval(from: from, ending: StayEnding(node: to, atoms: []))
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
    
    /// Whether every instant the intervals share lies in a closed stage; `nil` where they share none. The nodes lie on
    /// whole numbers, so a gap between stages holds a half, and the halves are checked.
    private func isCovered(_ frames: [StageFrame], _ intervals: [StayInterval], _ values: [Int]) -> Bool? {
        let first = intervals.map { 2 * values[$0.from ?? 0] }.max() ?? 0
        let last = intervals.map { 2 * values[$0.ending?.node ?? 0] }.min() ?? 0
        guard first <= last else { return nil }
        
        return (first...last).allSatisfy { instant in
            frames.contains { frame in
                let isStarted = frame.start.map { 2 * values[$0] <= instant } ?? true
                let isStopped = frame.stop.map { 2 * values[$0] < instant } ?? false
                
                return isStarted && !isStopped
            }
        }
    }
}
