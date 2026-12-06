//
//  TruthQuestionTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

@Suite("Truth Question Tests")
struct TruthQuestionTests {
    // MARK: - Property
    /// Orin keeps watch at the port at hour 12 of day 14, three days from the capital, where Kael feasts with others at
    /// hour 12 of day 15.
    private static let watch = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person"}"#,
        #"{"type": "entity", "id": "orin", "kind": "person"}"#,
        #"{"type": "entity", "id": "capital", "kind": "place"}"#,
        #"{"type": "entity", "id": "port", "kind": "place"}"#,
        #"{"type": "route", "id": "rt_road", "a": "port", "b": "capital", "travel": {"day": 3}}"#,
        TimeFixture.event("ev_feast", #"""
            "time": {"at": {"year": 1, "month": 1, "day": 15, "hour": 12}}, "place": "capital", "others": true,
            "participants": [{"entity": "kael"}]
            """#),
        TimeFixture.event("ev_watch", #"""
            "time": {"at": {"year": 1, "month": 1, "day": 14, "hour": 12}}, "place": "port",
            "participants": [{"entity": "orin"}]
            """#)
    ]
    /// The council begins and ends on day 1, and the vote is at hour 8 of that day.
    private static let council = [
        TimeFixture.calendar,
        TimeFixture.event("ev_council", TimeFixture.day(1)),
        TimeFixture.event("ev_vote", #""time": {"at": {"year": 1, "month": 1, "day": 1, "hour": 8}}"#)
    ]
    
    private let fixture = QuestionFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("each item is answered with its truth in the order asked, or not-in-canon where it names no record")
    func answersItems() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"items": [{"label": "alive", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}},
                       {"label": "ten", "proposition": {"age": {"entity": "mara", "value": 10, "at": "ev_feast"}}},
                       {"label": "nobody", "proposition": {"exists": {"entity": "nobody", "at": "ev_feast"}}},
                       {"label": "kind", "proposition": {"exists": {"entity": "ev_birth", "at": "ev_feast"}}},
                       {"label": "late", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_birth"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "alive", "truth": "true"}, {"label": "ten", "truth": "true"},
                       {"label": "nobody", "truth": "not-in-canon"}, {"label": "kind", "truth": "not-in-canon"},
                       {"label": "late", "truth": "false"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("an item is true over marks only where it holds wherever the marks may lie")
    func answersMarks() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"marks": {"scene": {"time": {"at": {"year": 11}}},
                       "later": {"time": {"after": {"mark": "scene"}, "offset": {"year": 1}}}},
             "items": [{"label": "after birth", "proposition": {"precedes": {"a": "ev_birth", "b": "ev_feast"}}},
                       {"label": "alive", "proposition": {"exists": {"entity": "mara", "at": {"mark": "later"}}}},
                       {"label": "at the feast", "proposition": {"when": {"point": {"mark": "scene"},
                        "time": {"after": "ev_feast"}}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "after birth", "truth": "true"}, {"label": "alive", "truth": "true"},
                       {"label": "at the feast", "truth": "open"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("over a subset an item is true or false where the subset decides it, and undecided otherwise, never open")
    func answersOverSubset() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"marks": {"scene": {"time": {"at": {"year": 11}}}},
             "subset": ["ev_birth", "ev_feast"],
             "items": [{"label": "after birth", "proposition": {"precedes": {"a": "ev_birth", "b": "ev_feast"}}},
                       {"label": "late", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_birth"}}},
                       {"label": "before death", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_death"}}},
                       {"label": "at the feast", "proposition": {"when": {"point": {"mark": "scene"},
                        "time": {"after": "ev_feast"}}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "after birth", "truth": "true"}, {"label": "late", "truth": "false"},
                       {"label": "before death", "truth": "undecided"},
                       {"label": "at the feast", "truth": "undecided"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("without grounds asked, or with false, no item holds grounds")
    func answersWithoutGrounds() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"grounds": false,
             "items": [{"label": "alive", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == (try fixture.expected(#"{"items": [{"label": "alive", "truth": "true"}]}"#)))
    }
    
    @Test("the grounds of a true item are the records a deletion filter leaves, and not-in-canon holds none")
    func groundsTrue() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"grounds": true,
             "items": [{"label": "alive", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}},
                       {"label": "after birth", "proposition": {"precedes": {"a": "ev_birth", "b": "ev_feast"}}},
                       {"label": "nobody", "proposition": {"exists": {"entity": "nobody", "at": "ev_feast"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        // Her entry in the feast holds her in a stage there, so the feast alone decides it.
        let expected = try fixture.expected(#"""
            {"items": [{"label": "alive", "truth": "true", "grounds": {"records": ["ev_feast"]}},
                       {"label": "after birth", "truth": "true", "grounds": {"records": ["ev_birth", "ev_feast"]}},
                       {"label": "nobody", "truth": "not-in-canon"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("the grounds of a false item are the records that alone make it false")
    func groundsFalse() throws {
        // Given
        let world = try fixture.world(Self.watch)
        let input = #"""
            {"grounds": true,
             "items": [{"label": "at the feast", "proposition": {"did": {"entity": "orin", "event": "ev_feast"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "at the feast", "truth": "false",
                        "grounds": {"records": ["ev_feast", "ev_watch"]}}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("over a subset the records are of the subset, the marks are not listed, and an undecided item holds none")
    func groundsOverSubset() throws {
        // Given
        let world = try fixture.world()
        let input = #"""
            {"marks": {"scene": {"time": {"at": {"year": 11}}}},
             "subset": ["ev_birth", "ev_feast"],
             "grounds": true,
             "items": [{"label": "after birth", "proposition": {"precedes": {"a": "ev_birth", "b": "ev_feast"}}},
                       {"label": "scene", "proposition": {"when": {"point": {"mark": "scene"},
                        "time": {"after": "ev_birth"}}}},
                       {"label": "before death", "proposition": {"precedes": {"a": "ev_feast", "b": "ev_death"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        let expected = try fixture.expected(#"""
            {"items": [{"label": "after birth", "truth": "true", "grounds": {"records": ["ev_birth", "ev_feast"]}},
                       {"label": "scene", "truth": "true", "grounds": {"records": ["ev_birth"]}},
                       {"label": "before death", "truth": "undecided"}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("the grounds of an open item are the readings whose values differ between its two sides")
    func groundsOpen() throws {
        // Given
        let world = try fixture.world(Self.council)
        let input = #"""
            {"grounds": true,
             "items": [{"label": "ends first", "proposition": {"precedes": {"a": "ev_council", "b": "ev_vote"}}}]}
            """#
        let sut = TruthQuestion(try fixture.input(input, in: world))
        
        // When
        let answer = try fixture.answer(of: sut)
        
        // Then
        // The vote is at some instant of hour 8, so the council's points and the lengths from them move with it.
        let councilEnd = #"{"event": "ev_council", "point": "end"}"#
        let councilStart = #"{"event": "ev_council", "point": "start"}"#
        let voteEnd = #"{"event": "ev_vote", "point": "end"}"#
        let voteStart = #"{"event": "ev_vote", "point": "start"}"#
        let holding = [
            Self.reading(councilEnd, Self.hours(0, 8)),
            Self.reading(councilStart, Self.hours(0, 8)),
            Self.length(councilEnd, councilStart, least: (-9, true), most: (0, false)),
            Self.length(councilEnd, voteEnd, least: (0, false), most: (9, true)),
            Self.length(councilEnd, voteStart, least: (0, false), most: (9, true)),
            Self.length(councilStart, voteEnd, least: (0, false), most: (9, true)),
            Self.length(councilStart, voteStart, least: (0, false), most: (9, true))
        ]
        let failing = [
            Self.reading(councilEnd, Self.hours(8, 23)),
            Self.reading(councilStart, Self.hours(0, 23)),
            Self.length(councilEnd, councilStart, least: (-24, true), most: (0, false)),
            Self.length(councilEnd, voteEnd, least: (-16, true), most: (1, true)),
            Self.length(councilEnd, voteStart, least: (-16, true), most: (0, true)),
            Self.length(councilStart, voteEnd, least: (-16, true), most: (9, true)),
            Self.length(councilStart, voteStart, least: (-16, true), most: (9, true))
        ]
        let grounds = #"""
            {"true": [\#(holding.joined(separator: ", "))], "false": [\#(failing.joined(separator: ", "))]}
            """#
        let expected = try fixture.expected(#"""
            {"items": [{"label": "ends first", "truth": "open", "grounds": \#(grounds)}]}
            """#)
        #expect(answer == expected)
    }
    
    @Test("a subset naming an id the world does not hold, or a value that is no id, refuses")
    func refusesSubset() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"subset": ["nobody", 3],
             "items": [{"label": "a", "proposition": {"exists": {"entity": "mara", "at": "ev_feast"}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == fixture.refusal([("/subset/0", .absent), ("/subset/1", .form)]))
    }
    
    @Test("marks no history can place refuse with one reason at marks")
    func refusesUnplacedMarks() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"marks": {"scene": {"time": [{"at": {"year": 2}}, {"at": {"year": 3}}]}},
             "items": [{"label": "a", "proposition": {"exists": {"entity": "mara", "at": {"mark": "scene"}}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == fixture.refusal([("/marks", .time)]))
    }
    
    @Test("an item or a mark not of its form refuses, and ids in items are not looked up")
    func refusesItems() throws {
        // Given
        let world = try fixture.world()
        let sut = fixture
        let input = #"""
            {"marks": {"Scene": {"time": {"at": {"year": 2}}},
                       "dawn": {"time": {"at": {"year": 2}}, "occurrence_of": "mara"}},
             "items": [{"proposition": {"exists": {"entity": "nobody", "at": {"mark": "dusk"}}}},
                       {"label": "b", "proposition": {"exists": {"entity": "mara"}}}]}
            """#
        
        // When
        let answer = sut.asked("truth", input, in: world)
        
        // Then
        #expect(answer == fixture.refusal([
            ("/items/0/label", .missing),
            ("/items/0/proposition/exists/at", .form),
            ("/items/1/proposition/exists/at", .missing),
            ("/marks/Scene", .form),
            ("/marks/dawn/occurrence_of", .mismatch)
        ]))
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func reading(_ thing: String, _ values: String) -> String {
        #"{"of": \#(thing), "values": \#(values)}"#
    }
    
    /// The range from an hour of day 1 of year 1 to another.
    private static func hours(_ earliest: Int, _ latest: Int) -> String {
        let date = #"{"year": 1, "month": 1, "day": 1, "hour": "#
        
        return #"{"earliest": \#(date)\#(earliest)}, "latest": \#(date)\#(latest)}}"#
    }
    
    /// The reading of the length from `first` to `second`, each bound a value and whether it is strict.
    private static func length(
        _ first: String,
        _ second: String,
        least: (value: Int, isStrict: Bool),
        most: (value: Int, isStrict: Bool)
    ) -> String {
        let least = #"{"value": \#(least.value), "strict": \#(least.isStrict)}"#
        let most = #"{"value": \#(most.value), "strict": \#(most.isStrict)}"#
        
        return reading(#"{"length": [\#(first), \#(second)]}"#, #"{"least": \#(least), "most": \#(most)}"#)
    }
}
