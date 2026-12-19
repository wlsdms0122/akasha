//
//  ResourceLimitsTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Resource Limits Tests")
struct ResourceLimitsTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("a limit set nowhere takes its default")
    func keepsDefaults() {
        // Given
        let sut = ResourceLimits()
        
        // When
        let values = ResourceLimit.allCases.map { sut[$0] }
        
        // Then
        #expect(ResourceLimit.allCases.map(\.name) == [
            "visits", "solutions", "stage_choices", "fit_searches", "periodic_routes", "tightening_rounds",
            "granule_steps", "occurrence_windows", "period_windows", "relaxation_branches"
        ])
        #expect(values == [200_000, 64, 256, 64, 6, 2_000, 4_096, 64, 4_096, 4_096])
    }
    
    @Test("a limit set on its own moves no other")
    func setsEachOnItsOwn() {
        // Given
        let sut = ResourceLimits([.visits: 1, .granuleSteps: 9_007_199_254_740_991])
        
        // When
        let values = ResourceLimit.allCases.map { sut[$0] }
        
        // Then
        #expect(values == [1, 64, 256, 64, 6, 2_000, 9_007_199_254_740_991, 64, 4_096, 4_096])
    }
    
    @Test("a count past its limit is refused and names the limit as reached, and one within it does not")
    func recordsReached() {
        // Given
        let sut = ResourceLimits([.visits: 1, .solutions: 1])
        
        // When
        let allowed = [
            sut.allows(1, within: .visits),
            sut.allows(2, within: .visits),
            sut.allows(2, within: .solutions),
            sut.allows(2, within: .visits),
            sut.allows(64, within: .fitSearches)
        ]
        
        // Then
        #expect(allowed == [true, false, false, false, true])
        #expect(sut.reached == [.solutions, .visits])
    }
    
    @Test("limits that stopped no work leave none reached")
    func leavesUncut() {
        // Given
        let sut = ResourceLimits()
        
        // When
        let allowed = sut.allows(200_000, within: .visits)
        
        // Then
        #expect(allowed)
        #expect(sut.reached.isEmpty)
    }
    
    // MARK: - Public
    // MARK: - Private
}
