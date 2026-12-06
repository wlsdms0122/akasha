//
//  WorkBudgetTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Work Budget Tests")
struct WorkBudgetTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("the default search limit gives every bound its value without the option")
    func keepsDefaults() {
        // Given
        let sut = WorkBudget(search: WorkBudget.defaultSearch)
        
        // When
        let bounds = [
            sut.visits,
            sut.solutions,
            sut.alternatives,
            sut.stageChoices,
            sut.fitSearches,
            sut.periodicRoutes,
            sut.rounds,
            sut.steps
        ]
        
        // Then
        #expect(bounds == [200_000, 64, 64, 256, 64, 6, 2_000, 4_096])
    }
    
    @Test("each bound grows in proportion to the search limit, and the routes so that their ways do")
    func growsWithSearch() {
        // Given
        let sut = WorkBudget(search: 10 * WorkBudget.defaultSearch)
        
        // When
        let bounds = [sut.visits, sut.alternatives, sut.stageChoices, sut.periodicRoutes, sut.rounds]
        
        // Then
        #expect(bounds == [2_000_000, 640, 2_560, 9, 20_000])
    }
    
    @Test("a small search limit leaves each bound at least 1, and the largest overflows none")
    func staysPositive() {
        // Given
        let sut = (small: WorkBudget(search: 1), large: WorkBudget(search: 9_007_199_254_740_991))
        
        // When
        let bounds = (
            small: [sut.small.alternatives, sut.small.periodicRoutes, sut.small.rounds],
            large: [sut.large.steps, sut.large.periodicRoutes]
        )
        
        // Then
        #expect(bounds.small == [1, 1, 1])
        #expect(bounds.large == [Int.max, 41])
    }
    
    @Test("a count past its bound is refused and makes the budget cut, and one within it does not")
    func recordsCut() {
        // Given
        let sut = (within: WorkBudget(search: 1), past: WorkBudget(search: 1))
        
        // When
        let allowed = (within: sut.within.allows(1, upTo: 1), past: sut.past.allows(2, upTo: 1))
        
        // Then
        #expect(allowed.within && !sut.within.isCut)
        #expect(!allowed.past && sut.past.isCut)
    }
    
    // MARK: - Public
    // MARK: - Private
}
