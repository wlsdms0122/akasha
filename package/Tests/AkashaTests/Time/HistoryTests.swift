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
    /// Eight events in month 1, each not on day 2, leave 256 choices, past the 64 the search visits. The first 64 all
    /// take one side of day 2 for `ev_a`, though histories place it anywhere in the month but day 2.
    private static let negatedRecords = [TimeFixture.calendar] + "abcdefgh".flatMap { letter in
        [
            #"{"type": "event", "id": "ev_\#(letter)", "summary": "s", "time": {"at": {"year": 1, "month": 1}}}"#,
            #"""
            {"type": "statement", "id": "st_\#(letter)",
             "holds": {"not": {"when": {"point": "ev_\#(letter)", "time": {"at": {"year": 1, "month": 1, "day": 2}}}}}}
            """#
        ]
    }
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a point's range counts hours after instant 0, its end open where no history reaches it")
    func readsRanges() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.records)).history()
        
        // When
        let range = sut.range(of: .event("ev_b", .start))
        let absent = sut.range(of: .event("ev_c", .start))
        
        // Then
        #expect(range == DistanceRange(least: Bound(48), most: Bound(72, isStrict: true)))
        #expect(absent == nil)
    }
    
    @Test("a distance between two points is bounded by what every history allows")
    func readsDistances() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.records)).history()
        
        // When
        let distance = sut.distance(from: .event("ev_a", .start), to: .event("ev_b", .start))
        let backward = sut.distance(from: .event("ev_b", .end), to: .event("ev_a", .end))
        
        // Then
        #expect(distance == DistanceRange(least: Bound(24, isStrict: true), most: Bound(72, isStrict: true)))
        #expect(backward == DistanceRange(least: Bound(-72, isStrict: true), most: Bound(-24, isStrict: true)))
    }
    
    @Test("a range is written as the dates of the reference calendar's last unit holding its ends")
    func writesRangesAsDates() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.records)).history()
        
        // When
        let range = sut.timeRange(of: .event("ev_b", .end))
        
        // Then
        #expect(range.earliest == fixture.date(1, 1, 3, 0))
        #expect(range.latest == fixture.date(1, 1, 3, 23))
    }
    
    @Test("a range holds every history's placement where the choices are too many to visit")
    func widensRangesPastTheSearchLimit() throws {
        // Given
        let sut = try TimePhase(canon: try fixture.canon(Self.negatedRecords)).history()
        let month = DistanceRange(least: Bound(0), most: Bound(744, isStrict: true))
        
        // When
        let range = try #require(sut.range(of: .event("ev_a", .start)))
        
        // Then
        #expect(range.joined(with: month) == range)
    }
    
    // MARK: - Public
    // MARK: - Private
}
