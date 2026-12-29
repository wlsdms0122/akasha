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
    
    @Test("limits that stopped work count where what it gives is not exact, and those reached before count still",
          arguments: [(true, [ResourceLimit.visits]), (false, [.solutions, .visits])])
    func disregardsExactWork(isExact: Bool, reached: [ResourceLimit]) {
        // Given
        let sut = ResourceLimits([.visits: 1, .solutions: 1])
        _ = sut.allows(2, within: .visits)
        
        // When
        let allowed = sut.disregarding(where: { _ in isExact }) { sut.allows(2, within: .solutions) }
        
        // Then
        #expect(!allowed)
        #expect(sut.reached == reached)
    }
    
    @Test("a lowered limit is the least of the two and at least 1, and what stops at it stops none of the first",
          arguments: [(4, 4), (0, 1), (100, 16)])
    func lowersOneLimit(value: Int, lowered: Int) {
        // Given
        let sut = ResourceLimits([.visits: 16, .solutions: 2])
        
        // When
        let limits = sut.lowering(.visits, to: value)
        _ = limits.allows(17, within: .visits)
        
        // Then
        #expect([limits[.visits], limits[.solutions]] == [lowered, 2])
        #expect(limits.reached == [.visits])
        #expect(sut.reached.isEmpty)
    }
    
    @Test("a problem is solved once under the same limits, and again under renewed ones, which record what it stops at")
    func answersOnce() {
        // Given
        let sut = ResourceLimits([.visits: 1])
        let renewed = sut.renewed
        let problem = CountedProblem()
        
        // When
        let answers = [sut, sut, renewed].map { limits in
            ResourceLimits.$current.withValue(limits) { limits.answer(to: problem) }
        }
        
        // Then
        #expect(answers == [1, 1, 2])
        #expect([sut, renewed].map(\.reached) == [[.visits], [.visits]])
    }
    
    // MARK: - Public
    // MARK: - Private
}
