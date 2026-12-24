//
//  FitReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// Where a released point can lie, decided by one search at a time.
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
    private static let monthStart: BigInteger = 31 * 24
    private static let dayFour = monthStart + 3 * 24
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("one search decides the stretch a placement lies in and leaves the rest undecided, naming its limit")
    func leavesRestUndecided() throws {
        // Given
        let canon = try fixture.canon(Self.fair)
        let sut = FitReader(canon: canon, point: .event("ev_fair", .start))
        // One search with the point held within an interval.
        let limits = ResourceLimits([.fitSearches: 1])
        
        // When
        let answer = ResourceLimits.$current.withValue(limits) {
            sut.answer(within: DistanceRange(least: Bound(0), most: Bound(Self.dayFour + 24)))
        }
        
        // Then
        let expected = FitAnswer(
            stretches: CellSet([
                DistanceRange(least: Bound(Self.monthStart), most: Bound(Self.dayFour, isStrict: true))
            ]),
            undecided: CellSet([
                DistanceRange(least: Bound(0), most: Bound(Self.monthStart, isStrict: true)),
                DistanceRange(least: Bound(Self.dayFour), most: Bound(Self.dayFour + 24))
            ])
        )
        #expect(answer == expected)
        #expect(limits.reached == [.fitSearches])
    }
    
    // MARK: - Public
    // MARK: - Private
}
