//
//  PlaceContainmentTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// What contains what, and which places a free mover's position may hold.
@Suite("Place Containment Tests")
struct PlaceContainmentTests {
    // MARK: - Property
    /// A ship a voyage moves, with a cabin in it; a raft that only takes part in an event at the dock, which lies in
    /// the ship, with a crate in the raft; and a barge that only takes part in an event at the quay, with a sack in it.
    private static let harbour = [
        TimeFixture.calendar,
        place("sea", within: nil),
        place("quay", within: nil),
        place("ship", within: "sea"),
        place("cabin", within: "ship"),
        place("dock", within: "ship"),
        place("raft", within: "sea"),
        place("crate", within: "raft"),
        place("barge", within: "quay"),
        place("sack", within: "barge"),
        TimeFixture.event(
            "ev_voyage",
            #"\#(TimeFixture.day(2)), "effects": [{"kind": "location", "entity": "ship", "place": "quay"}]"#
        ),
        TimeFixture.event(
            "ev_mooring",
            #"\#(TimeFixture.day(3)), "place": "dock", "participants": [{"entity": "raft"}]"#
        ),
        TimeFixture.event(
            "ev_loading",
            #"\#(TimeFixture.day(4)), "place": "quay", "participants": [{"entity": "barge"}]"#
        )
    ]
    
    /// A town in a land, with a tower in its yard and a cell in that, and a shed. The town, the tower and the shed end.
    private static let town = [
        TimeFixture.calendar,
        place("land", within: nil),
        place("town", within: "land"),
        place("yard", within: "town"),
        place("tower", within: "yard"),
        place("cell", within: "tower"),
        place("shed", within: "land"),
        TimeFixture.event(
            "ev_fall",
            #"\#(TimeFixture.day(5)), "effects": [\#(ends("town")), \#(ends("tower")), \#(ends("shed"))]"#
        )
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a place a free mover may hold may lie in any other place, as the mover's position may be anywhere")
    func findsPlacesFreeMoversMayHold() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.harbour))
        
        // When
        let held = ["ship", "cabin", "crate", "sack", "quay", "sea"].filter {
            sut.possibleContainers(of: $0).count == sut.places.count - 1
        }
        
        // Then
        #expect(held == ["ship", "cabin", "crate"])
    }
    
    @Test("in a world with no mover a place may lie only in the places up its chain")
    func findsChainWithoutMovers() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Array(Self.harbour.prefix(10))))
        
        // When
        let containers = sut.possibleContainers(of: "crate")
        
        // Then
        #expect(containers == ["raft", "sea"])
    }
    
    @Test("the places a place contains with no mover between stop at each mover below it, a mover keeping its own")
    func findsFixedRuns() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.harbour))
        
        // When
        let runs = ["quay", "sea", "raft", "ship", "cabin"].map { sut.fixedRuns(of: $0) }
        
        // Then
        #expect(sut.places == ["quay", "barge", "sack", "sea", "raft", "crate", "ship", "cabin", "dock"])
        #expect(runs == [[1...1], [4...4], [5...6], [7...9], [8...8]])
    }
    
    @Test("the places that contain a place at every instant stop at the first mover above it, that mover among them")
    func findsFixedContainers() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.harbour))
        
        // When
        let containers = ["crate", "cabin", "raft", "quay"].map { sut.fixedContainers(of: $0) }
        
        // Then
        #expect(containers == [["raft"], ["ship"], [], []])
    }
    
    @Test("a place excluded takes with it the places in it with no mover between, not those a mover may take out")
    func excludesPlacesNoMoverTakesOut() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.harbour))
        
        // When
        let pieces = sut.pieces(of: "quay", excluding: "sea")
        
        // Then
        #expect(pieces.map(\.run) == [1...1, 2...3, 4...4, 5...6, 7...9])
        #expect(pieces.map(\.mover) == [nil, "barge", nil, "raft", "ship"])
        #expect(pieces.map(\.isInside) == [true, false, false, false, false])
    }
    
    @Test("a place within one that may not exist is a free mover, and a place within that place is not")
    func readsPlaceWithinEndedPlaceAsMover() throws {
        // Given
        let fallen = #"{"kind": "exists", "entity": "quay", "ends": true}"#
        let end = TimeFixture.event("ev_fall", #"\#(TimeFixture.day(5)), "effects": [\#(fallen)]"#)
        let sut = PlaceContainment(canon: try fixture.canon(Array(Self.harbour.prefix(10)) + [end]))
        
        // When
        let movers = sut.movers
        let loose = sut.loose
        
        // Then
        #expect(movers == ["barge"])
        #expect(loose == ["barge"])
        #expect(sut.free == ["barge"])
        #expect(sut.fixedContainers(of: "sack") == ["barge"])
    }
    
    @Test("a place within one that may not exist is not loose where it moves", arguments: ["ship", "raft"])
    func readsMovedPlaceAsNotLoose(place: String) throws {
        // Given
        let fallen = #"{"kind": "exists", "entity": "sea", "ends": true}"#
        let end = TimeFixture.event("ev_dry", #"\#(TimeFixture.day(5)), "effects": [\#(fallen)]"#)
        let sut = PlaceContainment(canon: try fixture.canon(Self.harbour + [end]))
        
        // When
        let isLoose = sut.loose.contains(place)
        
        // Then
        #expect(!isLoose)
        #expect(sut.free.contains(place))
    }
    
    @Test("a place is adrift where it or one it is within may lie elsewhere while it exists", arguments: [
        (town, ["yard", "tower", "cell"], ["land", "town", "shed"]),
        (harbour, ["ship", "cabin", "dock", "raft"], ["sea", "quay"])
    ])
    func tellsWhatIsAdrift(records: [String], adrift: [String], fast: [String]) throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(records))
        
        // When
        let found = (adrift + fast).filter(sut.isAdrift)
        
        // Then
        #expect(found == adrift)
    }
    
    @Test("a position in a tower of a yard may lead on where the yard lies, as the yard outlives its town")
    func findsPlacesPositionsMayLeadTo() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.town))
        
        // When
        let onward = ["yard", "tower", "shed"].map(sut.onward)
        
        // Then
        #expect(onward == [.loose("yard"), .loose("yard"), .none])
        #expect(sut.looseContainers(of: "cell") == ["cell", "yard"])
        #expect(sut.looseContainers(of: "shed").isEmpty)
    }
    
    @Test("the runs of places a position may hold in another mover's tree leave out its own and what no mover holds")
    func findsRunsUnderOtherMovers() throws {
        // Given
        let sut = PlaceContainment(canon: try fixture.canon(Self.town))
        
        // When
        let runs = sut.outerRuns(for: "yard")
        
        // Then
        let places = runs.map { entry in entry.run.map { sut.places[$0 - 1] } }
        #expect(runs.map(\.outer) == ["shed", "town", "tower", "cell"])
        #expect(places == [["shed"], ["town"], ["tower"], ["cell"]])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func ends(_ place: String) -> String {
        #"{"kind": "exists", "entity": "\#(place)", "ends": true}"#
    }
    
    private static func place(_ id: String, within: String?) -> String {
        let nesting = within.map { #", "within": "\#($0)""# } ?? ""
        
        return #"{"type": "entity", "id": "\#(id)", "kind": "place"\#(nesting)}"#
    }
}
