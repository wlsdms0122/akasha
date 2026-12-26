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
    
    /// A town with a hall in it, a road to the town and faster ways to the hall alone, one of them a door that takes no
    /// time, and a barn in a village no route joins.
    private static let inner = [TimeFixture.calendar] + [
        #"{"type": "entity", "id": "pl_a", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_b", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_hall", "kind": "place", "within": "pl_b"}"#,
        #"{"type": "entity", "id": "pl_village", "kind": "place"}"#,
        #"{"type": "entity", "id": "pl_barn", "kind": "place", "within": "pl_village"}"#,
        #"{"type": "entity", "id": "pl_mill", "kind": "place"}"#,
        route("rt_a", days: 3, means: nil),
        route("rt_b", to: "pl_hall", days: 1, means: nil),
        route("rt_c", to: "pl_barn", days: 2, means: nil),
        route("rt_d", from: "pl_mill", to: "pl_hall", days: 0, means: nil)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("of several routes the fastest keeps the least id of the fastest general route and of each means")
    func keepsFastestOfEachKind() throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.routes)).history().travel
        
        // When
        let fastest = sut.fastest(of: sut.routes.indices.map { TripRoute(index: $0, isBounding: true) })
        
        // Then
        #expect(fastest.map(\.index) == [1, 4, 5])
    }
    
    @Test("of routes of different kinds the fastest keeps each")
    func keepsEachKind() throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.routes)).history().travel
        
        // When
        let fastest = sut.fastest(of: [3, 0].map { TripRoute(index: $0, isBounding: true) })
        
        // Then
        #expect(fastest.map(\.index) == [0, 3])
    }
    
    @Test("of routes that bound a trip and routes that do not the fastest keeps each")
    func keepsFastestThatBounds() throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.routes)).history().travel
        let led = [
            TripRoute(index: 0, isBounding: true),
            TripRoute(index: 1, isBounding: false),
            TripRoute(index: 2, isBounding: false)
        ]
        
        // When
        let fastest = sut.fastest(of: led)
        
        // Then
        #expect(fastest == [TripRoute(index: 0, isBounding: true), TripRoute(index: 1, isBounding: false)])
    }
    
    @Test("a route may bound a trip where it takes time and its places may contain the ends", arguments: [
        ("pl_a", "pl_hall", true),
        ("pl_hall", "pl_a", true),
        ("pl_a", "pl_village", false),
        ("pl_mill", "pl_hall", false)
    ])
    func tellsWhatMayBound(place: String, other: String, expected: Bool) throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.inner)).history().travel
        
        // When
        let mayBound = sut.mayBound(place, other)
        
        // Then
        #expect(mayBound == expected)
    }
    
    @Test("a route with a means bounds no trip that has none")
    func tellsNoRouteWithMeans() throws {
        // Given
        let canon = try fixture.canon(Self.routes.prefix(3) + [Self.route("rt_a", days: 3, means: "boat")])
        let sut = try TimePhase(canon: canon).history().travel
        
        // When
        let mayBound = sut.mayBound("pl_a", "pl_b")
        
        // Then
        #expect(!mayBound)
    }
    
    @Test("a trip to a place takes the ways to what is in it where a route of its own or a door bounds it", arguments: [
        ("pl_a", "pl_b", 24),
        ("pl_b", "pl_a", 24),
        ("pl_a", "pl_hall", 24),
        ("pl_a", "pl_village", nil),
        ("pl_a", "pl_barn", 48),
        ("pl_mill", "pl_b", 0),
        ("pl_b", "pl_hall", 0)
    ] as [(String, String, BigInteger?)])
    func leadsInside(place: String, other: String, hours: BigInteger?) throws {
        // Given
        let sut = try TimePhase(canon: fixture.canon(Self.inner)).history().travel
        
        // When
        let leading = sut.leading(place, other, where: sut.containment.isStatic)
        let time = sut.time(between: place, and: other, taking: leading, means: nil)
        
        // Then
        #expect(time?.value == hours)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func route(
        _ id: String,
        from: String = "pl_a",
        to: String = "pl_b",
        days: Int,
        means: String?
    ) -> String {
        let byMeans = means.map { #", "means": "\#($0)""# } ?? ""
        
        return #"{"type": "route", "id": "\#(id)", "a": "\#(from)", "b": "\#(to)", "#
            + #""travel": {"day": \#(days)}\#(byMeans)}"#
    }
}
