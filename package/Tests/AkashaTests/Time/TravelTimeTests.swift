//
//  TravelTimeTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The travel times of trips, read from the routes that serve them.
@Suite("Travel Time Tests")
struct TravelTimeTests {
    // MARK: - Property
    /// Two places joined by three general routes, two by carriage and one by boat; `rt_b` and `rt_c` tie.
    private static let routes = [TimeFixture.calendar] + [
        #"{"type": "entity", "id": "pl_a", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_b", "kind": "place"}"#,
        route("rt_a", days: 3, means: nil),
        route("rt_b", days: 2, means: nil),
        route("rt_c", days: 2, means: nil),
        route("rt_d", days: 5, means: "carriage"),
        route("rt_e", days: 4, means: "carriage"),
        route("rt_f", days: 1, means: "boat")
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("of several routes the fastest keeps the least id of the fastest general route and of each means")
    func keepsFastestOfEachKind() throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.routes)).history().travel
        
        // When
        let fastest = sut.fastest(of: Array(sut.routes.indices))
        
        // Then
        #expect(fastest == [1, 4, 5])
    }
    
    @Test("of routes of different kinds the fastest keeps each")
    func keepsEachKind() throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.routes)).history().travel
        
        // When
        let fastest = sut.fastest(of: [3, 0])
        
        // Then
        #expect(fastest == [0, 3])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func route(_ id: String, days: Int, means: String?) -> String {
        let byMeans = means.map { #", "means": "\#($0)""# } ?? ""
        
        return #"{"type": "route", "id": "\#(id)", "a": "pl_a", "b": "pl_b", "travel": {"day": \#(days)}\#(byMeans)}"#
    }
}
