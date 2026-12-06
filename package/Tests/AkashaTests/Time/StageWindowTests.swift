//
//  StageWindowTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// A proposition whose `at` is a window, read on its failing side: false at every instant the window allows, solved by
/// the time stage and read across its histories.
@Suite("Stage Window Tests")
struct StageWindowTests {
    // MARK: - Property
    /// Kael is calm until a record changes his mood; the window opens with `ev_open` in year 3.
    private static let people = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person", "attributes": {"mood": "calm"}}"#,
        #"{"type": "entity", "id": "mara", "kind": "person"}"#,
        #"{"type": "entity", "id": "osric", "kind": "person"}"#,
        #"{"type": "entity", "id": "ida", "kind": "person"}"#,
        #"{"type": "entity", "id": "town", "kind": "place"}"#,
        #"{"type": "entity", "id": "inn", "kind": "place", "within": "town"}"#,
        #"{"type": "entity", "id": "keep", "kind": "place"}"#,
        event("ev_open", TimeFixture.year(3)),
        event("ev_poison", #"\#(TimeFixture.year(1)), "participants": [{"entity": "osric"}]"#)
    ]
    /// From the start of year 3 up to the end of year 4.
    private static let closed = #"""
        [{"after": "ev_open"}, {"after": "ev_open", "offset": {"least": {"year": 0}, "most": {"year": 1}}}]
        """#
    /// From the start of year 3 on, without end.
    private static let open = #"{"after": "ev_open"}"#
    /// At night, in any day: not one interval.
    private static let nights = #"{"part": "night"}"#
    private static let poisoned = #"{"did": {"entity": "osric", "event": "ev_poison"}}"#
    /// Nobody but Kael and Osric knows that Osric poisoned, from year 3 up to the end of year 4.
    private static let secret = people + [
        event("ev_mid", TimeFixture.year(4)),
        statement("st", #"{"not": \#(nobody(knows: #""that": \#(poisoned)"#, at: closed))}"#)
    ]
    /// Nobody believes x from year 3 on.
    private static let unbelieved = people + [
        event("ev_late", TimeFixture.year(5)),
        statement("st", #"{"not": {"believes": {"that": {"text": "x"}, "at": \#(open)}}}"#)
    ]
    
    /// Worlds that have a history.
    private static let soundWorlds: [[String]] = [
        people + [
            angering("ev_anger", year: 1),
            event("ev_calm", #"\#(TimeFixture.year(2)), "effects": [\#(mood("kael", "calm"))]"#),
            statement("st", #"{"not": \#(fluent("angry", at: closed))}"#)
        ],
        people + [angering("ev_anger", year: 6), statement("st", #"{"not": \#(fluent("angry", at: closed))}"#)],
        people + [statement("st", #"{"not": \#(fluent("angry", at: open))}"#)],
        people + [born("ev_birth", year: 6), statement("st", #"{"not": \#(exists(at: closed))}"#)],
        people + [
            born("ev_birth", year: 1),
            event(
                "ev_death",
                #"\#(TimeFixture.year(2)), "effects": [{"kind": "exists", "entity": "ida", "ends": true}]"#
            ),
            statement("st", #"{"not": \#(exists(at: open))}"#)
        ],
        people + [
            learning("ev_learn", "kael", year: 1, #""of": "ev_poison""#),
            learning("ev_forget", "kael", year: 2, #""of": "ev_poison", "ends": true"#),
            statement("st", #"{"not": \#(knows(at: closed))}"#)
        ],
        people + [
            learning("ev_learn", "kael", year: 6, #""of": "ev_poison""#),
            statement("st", #"{"not": \#(knows(at: closed))}"#)
        ],
        people + [
            believing("ev_omen", year: 1, ends: false),
            believing("ev_doubt", year: 2, ends: true),
            statement("st", #"{"not": \#(believes(at: open))}"#)
        ],
        people + [
            visiting("ev_visit", "inn", year: 6),
            statement("st", #"{"not": \#(located("town", at: closed))}"#)
        ],
        people + [
            event("ev_q", TimeFixture.year(6)),
            statement("st_a", located("keep", at: #""ev_q""#)),
            statement("st", #"{"not": \#(located("keep", at: closed))}"#)
        ],
        // Kael, whom the statement leaves out, learns inside the window, and Mara only after it.
        people + [
            learning("ev_learn", "kael", year: 4, #""of": "ev_poison""#),
            learning("ev_leak", "mara", year: 6, #""of": "ev_poison""#),
            statement("st", #"{"not": \#(nobody(knows: #""event": "ev_poison""#, at: closed))}"#)
        ]
    ]
    
    /// Worlds that leave no history, with the minimal set the refusal names.
    private static let conflicts: [([String], [String])] = [
        (
            people + [angering("ev_anger", year: 4), statement("st", #"{"not": \#(fluent("angry", at: closed))}"#)],
            ["ev_anger", "ev_open", "st"]
        ),
        // A stretch without end meets every window without end, wherever the records place the two.
        (
            people + [angering("ev_anger", year: 9), statement("st", #"{"not": \#(fluent("angry", at: open))}"#)],
            ["st"]
        ),
        // Calm before any change, Kael is calm in every window.
        (people + [statement("st", #"{"not": \#(fluent("calm", at: closed))}"#)], ["st"]),
        (
            people + [born("ev_birth", year: 4), statement("st", #"{"not": \#(exists(at: closed))}"#)],
            ["ev_birth", "ev_open", "st"]
        ),
        (
            people + [born("ev_birth", year: 9), statement("st", #"{"not": \#(exists(at: open))}"#)],
            ["st"]
        ),
        (
            people + [
                learning("ev_learn", "kael", year: 4, #""of": "ev_poison""#),
                statement("st", #"{"not": \#(knows(at: closed))}"#)
            ],
            ["ev_learn", "ev_open", "st"]
        ),
        (
            people + [
                believing("ev_omen", year: 4, ends: false),
                statement("st", #"{"not": \#(believes(at: closed))}"#)
            ],
            ["ev_omen", "ev_open", "st"]
        ),
        (
            people + [
                believing("ev_omen", year: 9, ends: false),
                statement("st", #"{"not": \#(believes(at: open))}"#)
            ],
            ["st"]
        ),
        (
            people + [
                visiting("ev_visit", "inn", year: 4),
                statement("st", #"{"not": \#(located("town", at: closed))}"#)
            ],
            ["ev_open", "ev_visit", "st"]
        ),
        // Kael believes from year 9 to year 10, which a window without end from year 3 meets.
        (
            people + [
                believing("ev_omen", year: 9, ends: false),
                believing("ev_doubt", year: 10, ends: true),
                statement("st", #"{"not": \#(believes(at: open))}"#)
            ],
            ["ev_omen", "ev_open", "st"]
        ),
        // Mara's position at `ev_q`, inside the window, is the keep.
        (
            people + [
                event("ev_q", TimeFixture.year(4)),
                statement("st_a", located("keep", at: #""ev_q""#)),
                statement("st", #"{"not": \#(located("keep", at: closed))}"#)
            ],
            ["ev_open", "ev_q", "st", "st_a"]
        ),
        // Nobody but Kael and Osric knows of the poisoning, nor that Osric did it, inside the window, yet Mara
        // learns.
        (
            people + [
                learning("ev_leak", "mara", year: 4, #""of": "ev_poison""#),
                statement("st", #"{"not": \#(nobody(knows: #""event": "ev_poison""#, at: closed))}"#)
            ],
            ["ev_leak", "ev_open", "st"]
        ),
        (
            people + [
                learning("ev_leak", "mara", year: 9, #""that": \#(poisoned)"#),
                statement("st", #"{"not": \#(nobody(knows: #""that": \#(poisoned)"#, at: open))}"#)
            ],
            ["st"]
        )
    ]
    
    /// A proposition over a window and its truth across the histories.
    private static let readings: [([String], String, Truth)] = [
        (people + [angering("ev_anger", year: 6)], fluent("angry", at: closed), .false),
        (people + [angering("ev_anger", year: 6)], #"{"not": \#(fluent("angry", at: closed))}"#, .true),
        (people + [angering("ev_anger", year: 4)], #"{"not": \#(fluent("angry", at: closed))}"#, .false),
        (people + [born("ev_birth", year: 6)], exists(at: closed), .false),
        (people + [born("ev_birth", year: 4)], #"{"not": \#(exists(at: closed))}"#, .false),
        (
            people + [learning("ev_learn", "kael", year: 4, #""of": "ev_poison""#)],
            #"{"not": \#(knows(at: open))}"#,
            .false
        ),
        // A coming to know through no recorded way may lie in the window.
        (
            people + [learning("ev_learn", "kael", year: 6, #""of": "ev_poison""#)],
            #"{"not": \#(knows(at: closed))}"#,
            .open
        ),
        // Failing at every night is not read, so no history is known where it holds; Kael is angry every night after
        // year 4 in every history.
        (people + [angering("ev_anger", year: 4)], #"{"not": \#(fluent("angry", at: nights))}"#, .undecided)
    ]
    /// Readings and worlds added last, of which one runs past the test alarm; not yet narrowed. Born in year 1, Ida is
    /// 3 in year 4. The statements close every other entity at every instant of their windows.
    private static let pending: [([String], String, Truth)] = [
        (people + [born("ev_birth", year: 1)], #"{"not": \#(age(3, at: closed))}"#, .false),
        (
            people + [born("ev_birth", year: 1), statement("st", #"{"not": \#(age(4, at: closed))}"#)],
            #"{"not": \#(age(4, at: closed))}"#,
            .true
        ),
        (secret, #"{"not": \#(nobody(knows: #""that": \#(poisoned)"#, at: #""ev_mid""#))}"#, .true),
        (secret, #"{"knows": {"entity": "mara", "that": \#(poisoned), "at": "ev_mid"}}"#, .false),
        (secret, nobody(knows: #""event": "ev_poison""#, at: #""ev_mid""#), .false),
        (unbelieved, believes(at: #""ev_late""#), .false),
        (unbelieved, #"{"believes": {"that": {"text": "x"}, "at": "ev_late"}}"#, .false),
        (people + [event("ev_late", TimeFixture.year(5))], believes(at: #""ev_late""#), .open)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a world whose propositions fail over their windows in a history is accepted", arguments: soundWorlds)
    func acceptsSoundWorlds(records: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a world whose proposition holds inside a negated window is refused with a minimal set", arguments: conflicts)
    func refusesConflicts(records: [String], ids: [String]) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records))
        
        // When
        let refusal = #expect(throws: StageRefusal<TimeReason>.self) { try sut.history() }
        
        // Then
        #expect(refusal?.reasons.map(\.id) == ids)
    }
    
    @Test("a negated window whose instants are not one interval rules out no history")
    func acceptsNights() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(Self.people + [
            Self.angering("ev_anger", year: 4),
            Self.statement("st", #"{"not": \#(Self.fluent("angry", at: Self.nights))}"#)
        ]))
        
        // When
        let history = try sut.history()
        
        // Then
        #expect(history.range(of: .event("ev_missing", .start)) == nil)
    }
    
    @Test("a proposition over a window is true, false or open across the histories", arguments: readings)
    func readsTruth(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a later proposition over a window is read too", arguments: pending)
    func readsPendingTruth(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func event(_ id: String, _ fields: String) -> String {
        TimeFixture.event(id, fields)
    }
    
    private static func statement(_ id: String, _ proposition: String) -> String {
        TimeFixture.statement(id, proposition)
    }
    
    private static func mood(_ entity: String, _ value: String) -> String {
        #"{"kind": "attribute", "entity": "\#(entity)", "key": "mood", "value": "\#(value)"}"#
    }
    
    /// An event in `year` that makes Kael angry.
    private static func angering(_ id: String, year: Int) -> String {
        event(id, #"\#(TimeFixture.year(year)), "effects": [\#(mood("kael", "angry"))]"#)
    }
    
    /// An event in `year` at which Ida's first stage starts.
    private static func born(_ id: String, year: Int) -> String {
        event(id, #"\#(TimeFixture.year(year)), "effects": [{"kind": "exists", "entity": "ida"}]"#)
    }
    
    /// An event in `year` whose one effect is a `learns` of `entity` with `fields`.
    private static func learning(_ id: String, _ entity: String, year: Int, _ fields: String) -> String {
        event(id, #"\#(TimeFixture.year(year)), "effects": [{"kind": "learns", "entity": "\#(entity)", \#(fields)}]"#)
    }
    
    /// An event in `year` whose one effect is a `believes` of Kael that x, or, with `ends`, its stop.
    private static func believing(_ id: String, year: Int, ends: Bool) -> String {
        let stop = ends ? #", "ends": true"# : ""
        
        return event(id, #"""
            \#(TimeFixture.year(year)),
            "effects": [{"kind": "believes", "entity": "kael", "claim": {"text": "x"}\#(stop)}]
            """#)
    }
    
    /// An event in `year` at `place` in which Mara takes part.
    private static func visiting(_ id: String, _ place: String, year: Int) -> String {
        event(id, #"\#(TimeFixture.year(year)), "place": "\#(place)", "participants": [{"entity": "mara"}]"#)
    }
    
    private static func fluent(_ value: String, at moment: String) -> String {
        #"{"fluent": {"attribute": {"entity": "kael", "key": "mood", "value": "\#(value)"}}, "at": \#(moment)}"#
    }
    
    private static func exists(at moment: String) -> String {
        #"{"exists": {"entity": "ida", "at": \#(moment)}}"#
    }
    
    private static func age(_ value: Int, at moment: String) -> String {
        #"{"age": {"entity": "ida", "value": \#(value), "at": \#(moment)}}"#
    }
    
    private static func knows(at moment: String) -> String {
        #"{"knows": {"entity": "kael", "event": "ev_poison", "at": \#(moment)}}"#
    }
    
    private static func believes(at moment: String) -> String {
        #"{"believes": {"entity": "kael", "that": {"text": "x"}, "at": \#(moment)}}"#
    }
    
    private static func located(_ place: String, at moment: String) -> String {
        #"{"located": {"entity": "mara", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    /// A `knows` without an entity, of what `knowledge`, an `event` or `that` field, gives, leaving Kael and Osric
    /// out.
    private static func nobody(knows knowledge: String, at moment: String) -> String {
        #"{"knows": {\#(knowledge), "at": \#(moment), "except": ["kael", "osric"]}}"#
    }
}
