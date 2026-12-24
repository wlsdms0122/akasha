//
//  SourceQuestionReaderTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("SourceQuestionReader Tests")
struct SourceQuestionReaderTests {
    // MARK: - Property
    /// The events of a world with Mara beside the fall of the city in the year 5, and those that need a source of her
    /// knowing the fall.
    private static let worlds: [(events: [String], by: [String])] = [
        ([tells(9)], ["ev_tells"]),
        ([learns(6), tells(9)], []),
        // A stop between the two, and one at the telling, leave it with no source; one before the source does not.
        ([learns(6), learns(7, ends, id: "ev_forgets"), tells(9)], ["ev_tells"]),
        ([learns(7), learns(6, ends, id: "ev_forgets"), tells(9)], []),
        // Knowing that lapses before the telling, and knowing renewed before the lapse, which then does not happen.
        ([learns(6, lasts), tells(12)], ["ev_tells"]),
        ([learns(6, lasts), learns(7, id: "ev_again"), tells(12)], []),
        ([learns(6, lasts), tells(7)], []),
        // A stop that lies after the last source in some history alone.
        ([learns(6), learns(8, id: "ev_again"), floating("ev_forgets", ends), tells(9)], ["ev_tells"]),
        // The year 40 goes on in the year 10: the later Mara knows what she learned in the year 30.
        (crossing + [learns(30, #", "stage": "ev_born""#), tells(12, stage: "ev_lands")], []),
        (crossing + [learns(12, #", "stage": "ev_lands""#), tells(30, stage: "ev_born")], ["ev_tells"]),
        // A lived stretch between the two leaves their order as it is.
        ([learns(6), sleeps(7), tells(9)], [])
    ]
    private static let crossing = [
        change("ev_born", 1, #"{"kind": "exists", "entity": "mara"}"#),
        change("ev_leaves", 40, #"{"kind": "exists", "entity": "mara", "ends": true}"#),
        change("ev_lands", 10, #"{"kind": "exists", "entity": "mara", "from": "ev_leaves"}"#)
    ]
    private static let ends = #", "ends": true"#
    private static let lasts = #", "lasts": {"year": 2}"#
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a telling needs a source where no one source gives a knowing that goes on to it in every history",
          arguments: Self.worlds)
    func listsTellings(events: [String], by: [String]) throws {
        // Given
        let sut = SourceQuestionReader(world: try fixture.world(Self.records + events))
        
        // When
        let questions = sut.questions(in: nil)
        
        // Then
        #expect(questions.flatMap(\.events) == (by.isEmpty ? [] : by + ["ev_fall"]))
    }
    
    @Test("an event selector is a source, a stop and a telling of each event it picks")
    func readsSelectors() throws {
        // Given
        let picking = #"{"place": "city"}"#
        let world = try fixture.world(Self.records + [
            TimeFixture.event("ev_feast", TimeFixture.year(8) + #", "place": "city""#),
            Self.learns(6, of: picking),
            Self.tells(9, of: picking)
        ])
        let sut = SourceQuestionReader(world: world)
        
        // When
        let questions = sut.questions(in: nil)
        
        // Then
        #expect(questions.map(\.events) == [["ev_tells", "ev_feast"]])
    }
    
    // MARK: - Public
    // MARK: - Private
    private static let records = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        #"{"type": "entity", "id": "oren", "kind": "person"}"#,
        #"{"type": "entity", "id": "city", "kind": "place"}"#,
        TimeFixture.event("ev_fall", TimeFixture.year(5) + #", "place": "city""#)
    ]
    
    private static func learns(
        _ year: Int,
        _ more: String = "",
        id: String = "ev_learns",
        of known: String = #""ev_fall""#
    ) -> String {
        change(id, year, #"{"kind": "learns", "entity": "mara", "of": \#(known)\#(more)}"#)
    }
    
    private static func tells(_ year: Int, stage: String? = nil, of known: String = #""ev_fall""#) -> String {
        let teller = stage.map { #"{"entity": "mara", "stage": "\#($0)"}"# } ?? #""mara""#
        
        return change(
            "ev_tells",
            year,
            #"{"kind": "learns", "entity": "oren", "of": \#(known), "from": \#(teller)}"#
        )
    }
    
    /// A learning of the fall that lies between the years 6 and 9.
    private static func floating(_ id: String, _ more: String) -> String {
        TimeFixture.event(id, #"""
            "time": [
                {"after": {"event": "ev_learns", "point": "end"}},
                {"before": {"event": "ev_tells", "point": "start"}}
            ],
            "effects": [{"kind": "learns", "entity": "mara", "of": "ev_fall"\#(more)}]
            """#)
    }
    
    private static func sleeps(_ year: Int) -> String {
        TimeFixture.event("ev_sleeps", #"""
            "time": {"at": {"year": \#(year)}}, "duration": {"month": 3},
            "participants": [{"entity": "mara", "lived": {"day": 1}}]
            """#)
    }
    
    private static func change(_ id: String, _ year: Int, _ effect: String) -> String {
        TimeFixture.event(id, #""time": {"at": {"year": \#(year)}}, "effects": [\#(effect)]"#)
    }
}
