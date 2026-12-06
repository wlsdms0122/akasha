//
//  FitReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Where a released point can lie, decided by witnesses where the world holds more than differences.
@Suite("Fit Reader Tests")
struct FitReaderTests {
    // MARK: - Property
    /// The fair's end is kept in day 3 of month 2 of year 1, and a statement puts its start in month 2 of any year.
    private static let fair = [
        TimeFixture.calendar,
        TimeFixture.event("ev_fair", #""time": {"at": {"year": 1, "month": 2, "day": 3}}"#),
        TimeFixture.statement("st_month", #"{"when": {"point": "ev_fair", "time": {"at": {"month": 2}}}}"#)
    ]
    /// Hour 0 of day 1 of month 2 of year 1, and of day 4.
    private static let monthStart = 31 * 24
    private static let dayFour = monthStart + 3 * 24
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("one search decides the witness's stretch and leaves the rest of the outer bound undecided")
    func leavesRestUndecided() throws {
        // Given
        let canon = try fixture.canon(Self.fair)
        let sut = FitReader(canon: canon, point: .event("ev_fair", .start))
        // The least search limit under which one search with the point held within an interval is made.
        let budget = WorkBudget(search: 3_125)
        
        // When
        let answer = WorkBudget.$current.withValue(budget) {
            sut.answer(within: DistanceRange(least: Bound(0), most: nil))
        }
        
        // Then
        let expected = FitAnswer(
            stretches: [DistanceRange(least: Bound(Self.monthStart), most: Bound(Self.dayFour, isStrict: true))],
            undecided: [DistanceRange(least: Bound(0), most: Bound(Self.monthStart, isStrict: true))]
        )
        #expect(answer == expected)
    }
    
    @Test("searches enough drop the instants no history holds, and nothing is left undecided")
    func decidesEveryInstant() throws {
        // Given
        let canon = try fixture.canon(Self.fair)
        let sut = FitReader(canon: canon, point: .event("ev_fair", .start))
        
        // When
        let answer = sut.answer(within: DistanceRange(least: Bound(0), most: nil))
        
        // Then
        let expected = FitAnswer(
            stretches: [DistanceRange(least: Bound(Self.monthStart), most: Bound(Self.dayFour, isStrict: true))]
        )
        #expect(answer == expected)
    }
    
    // MARK: - Public
    // MARK: - Private
}
