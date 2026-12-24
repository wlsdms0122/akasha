//
//  DecisionLevelsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// How the branches something was derived from are held by their levels, those past the last one told apart as one.
@Suite("Decision Levels Tests")
struct DecisionLevelsTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("what is derived from two is derived from the branches of either, and from no other")
    func joinsBranches() {
        // Given
        let first = DecisionLevels(3)
        let second = DecisionLevels(7)
        
        // When
        let sut = first.union(second)
        
        // Then
        #expect([0, 3, 5, 7, 63, 200].map(sut.contains) == [false, true, false, true, false, false])
        #expect(DecisionLevels.none.union(first) == first)
    }
    
    @Test("the last branch made is taken from the levels alone where it is told apart")
    func removesLastBranch() {
        // Given
        let sut = DecisionLevels(3).union(DecisionLevels(7))
        let deep = DecisionLevels(3).union(DecisionLevels(80))
        
        // When
        let left = sut.removing(7)
        let kept = deep.removing(80)
        
        // Then
        #expect(left == DecisionLevels(3))
        #expect(kept.contains(80))
    }
    
    @Test("levels past the last one told apart are held as one, so that none is taken as not derived from")
    func holdsDeepLevelsAsOne() {
        // Given
        let sut = DecisionLevels(100)
        
        // When
        let contained = [62, 63, 64, 100, 5_000].map(sut.contains)
        
        // Then
        #expect(contained == [false, true, true, true, true])
        #expect([0, 62, 63, 5_000].allSatisfy(DecisionLevels.all.contains))
    }
    
    // MARK: - Public
    // MARK: - Private
}
