//
//  HistoryTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("History Tests")
struct HistoryTests {
    // MARK: - Property
    /// `ev_b` begins on the day two days after the day `ev_a` begins, the third day of year 1.
    private static let records = [
        TimeFixture.calendar,
        #"{"type": "event", "id": "ev_a", "summary": "s", "time": {"at": {"year": 1, "month": 1, "day": 1}}}"#,
        #"{"type": "event", "id": "ev_b", "summary": "s", "time": {"after": "ev_a", "offset": {"day": 2}}}"#
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a point of no record has no range")
    func readsNoRangeOfAbsentPoint() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.records)).history()
        
        // When
        let absent = sut.range(of: .event("ev_c", .start))
        
        // Then
        #expect(absent == nil)
    }
    
    // MARK: - Public
    // MARK: - Private
}
