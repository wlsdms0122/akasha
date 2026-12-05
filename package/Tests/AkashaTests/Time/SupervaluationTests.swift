//
//  SupervaluationTests.swift
//  AkashaTests
//

import Testing
@testable import Akasha

/// The truth of propositions across the histories the records allow.
@Suite("Supervaluation Tests")
struct SupervaluationTests {
    // MARK: - Property
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let calmMara = #"""
        {"type": "entity", "id": "mara", "kind": "person", "attributes": {"mood": "calm"}}
        """#
    private static let born = #"{"kind": "exists", "entity": "mara"}"#
    private static let angry = #"{"kind": "attribute", "entity": "mara", "key": "mood", "value": "angry"}"#
    private static let saysX = #"{"kind": "says", "entity": "mara", "claim": {"text": "x"}}"#
    /// Events on days 1, 3 and 5, Mara born on day 3 and saying x on days 1 and 5, and an event of no time.
    private static let days = [
        TimeFixture.calendar,
        mara,
        #"{"type": "branch", "id": "br"}"#,
        TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(saysX)]"#),
        TimeFixture.event("ev_b", #"\#(TimeFixture.day(3)), "effects": [\#(born)]"#),
        TimeFixture.event("ev_c", #"\#(TimeFixture.day(5)), "effects": [\#(saysX)]"#),
        TimeFixture.event("ev_free", "")
    ]
    /// Mara is born in year 1, leaves in year 31 and arrives, as old as she left, in year 5; she meets someone in
    /// year 3, in year 6, and is angry from year 20 of her first stage.
    private static let traveller = [
        TimeFixture.calendar,
        mara,
        TimeFixture.event(
            "ev_arrive",
            #"\#(TimeFixture.year(5)), "effects": [{"kind": "exists", "entity": "mara", "from": "ev_depart"}]"#
        ),
        TimeFixture.event("ev_birth", #"\#(TimeFixture.year(1)), "effects": [\#(born)]"#),
        TimeFixture.event(
            "ev_depart",
            #"\#(TimeFixture.year(31)), "effects": [{"kind": "exists", "entity": "mara", "ends": true}]"#
        ),
        TimeFixture.event("ev_early", #"\#(TimeFixture.year(3)), "participants": [{"entity": "mara"}]"#),
        TimeFixture.event("ev_late", #"\#(TimeFixture.year(6)), "participants": [{"entity": "mara"}]"#),
        TimeFixture.event("ev_x", #"""
            \#(TimeFixture.year(20)),
            "effects": [{"kind": "attribute", "entity": "mara", "stage": "ev_birth", "key": "mood", "value": "angry"}],
            "participants": [{"entity": "mara"}]
            """#)
    ]
    /// Mara is born at hour 0 of year 1 and leaves `br_a` at hour 0 of year 31, arriving in `br_b` at hour 0 of year 5,
    /// as old as she left. Events of no participant lie at hour 12 of years 7 and 40.
    private static let crossing = [
        TimeFixture.calendar,
        mara,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        TimeFixture.event("ev_arrive", #"""
            "time": {"at": {"year": 5, "month": 1, "day": 1, "hour": 0}}, "branches": ["br_b"],
            "effects": [{"kind": "exists", "entity": "mara", "from": "ev_depart"}]
            """#),
        TimeFixture.event("ev_birth", #"""
            "time": {"at": {"year": 1, "month": 1, "day": 1, "hour": 0}}, "effects": [\#(born)]
            """#),
        TimeFixture.event("ev_depart", #"""
            "time": {"at": {"year": 31, "month": 1, "day": 1, "hour": 0}}, "branches": ["br_a"],
            "effects": [{"kind": "exists", "entity": "mara", "ends": true}]
            """#),
        TimeFixture.event("ev_q", #""time": {"at": {"year": 7, "month": 1, "day": 1, "hour": 12}}"#),
        TimeFixture.event("ev_x", #""time": {"at": {"year": 40, "month": 1, "day": 1, "hour": 12}}"#)
    ]
    /// Mara is born in year 1 and is angry from year 15. In `br_a` she is at a funeral at the inn in year 20, comes to
    /// believe x in year 25 and leaves in year 31, arriving in `br_b` in year 5 as old as she left. Kael is in both
    /// branches. A statement says rain in `br_a`, and another says no rain in `br_b`.
    private static let lines = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person"}"#,
        mara,
        #"{"type": "entity", "id": "inn", "kind": "place"}"#,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        TimeFixture.event("ev_anger", #"\#(TimeFixture.year(15)), "effects": [\#(angry)]"#),
        TimeFixture.event("ev_arrive", #"""
            \#(TimeFixture.year(5)), "branches": ["br_b"],
            "effects": [{"kind": "exists", "entity": "mara", "from": "ev_depart"}]
            """#),
        TimeFixture.event("ev_birth", #"\#(TimeFixture.year(1)), "effects": [\#(born)]"#),
        TimeFixture.event("ev_depart", #"""
            \#(TimeFixture.year(31)), "branches": ["br_a"],
            "effects": [{"kind": "exists", "entity": "mara", "ends": true}]
            """#),
        TimeFixture.event("ev_funeral", #"""
            \#(TimeFixture.year(20)), "branches": ["br_a"], "place": "inn", "participants": [{"entity": "mara"}]
            """#),
        TimeFixture.event("ev_omen", #"""
            \#(TimeFixture.year(25)), "branches": ["br_a"],
            "effects": [{"kind": "believes", "entity": "mara", "claim": {"text": "x"}}]
            """#),
        TimeFixture.event("ev_q", #""time": {"at": {"year": 7, "month": 1, "day": 1, "hour": 12}}"#),
        TimeFixture.event("ev_x", #""time": {"at": {"year": 40, "month": 1, "day": 1, "hour": 12}}"#),
        #"{"type": "statement", "id": "st_a", "branches": ["br_a"], "holds": {"text": "rain"}}"#,
        #"{"type": "statement", "id": "st_b", "branches": ["br_b"], "holds": {"not": {"text": "rain"}}}"#
    ]
    /// Kai is born in year 1. In the first loop he and Ana fall in year 12 and he dies in year 15; in the second he
    /// wakes in year 11 from that death.
    private static let loops = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "ana", "kind": "person"}"#,
        #"{"type": "entity", "id": "kai", "kind": "person"}"#,
        #"{"type": "branch", "id": "l1"}"#,
        #"{"type": "branch", "id": "l2"}"#,
        TimeFixture.event("ev_birth", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "kai"}]"#),
        TimeFixture.event("ev_die", #"""
            \#(TimeFixture.year(15)), "branches": ["l1"], "effects": [{"kind": "exists", "entity": "kai", "ends": true}]
            """#),
        TimeFixture.event("ev_fall", #"""
            \#(TimeFixture.year(12)), "branches": ["l1"], "participants": [{"entity": "kai"}, {"entity": "ana"}]
            """#),
        TimeFixture.event("ev_late", #""time": {"at": {"year": 13, "month": 1, "day": 1, "hour": 12}}"#),
        TimeFixture.event("ev_wake", #"""
            \#(TimeFixture.year(11)), "branches": ["l2"],
            "effects": [{"kind": "exists", "entity": "kai", "from": "ev_die"}]
            """#)
    ]
    /// Mara, calm until day 3, says x on day 1; a statement says the sky is red.
    private static let moods = [
        TimeFixture.calendar,
        calmMara,
        TimeFixture.event("ev_a", #"""
            \#(TimeFixture.day(1)), "participants": [{"entity": "mara", "role": "host"}],
            "effects": [{"kind": "says", "entity": "mara", "claim": {"text": "x"}}]
            """#),
        TimeFixture.event("ev_b", #"\#(TimeFixture.day(3)), "effects": [\#(angry)]"#),
        TimeFixture.event("ev_c", TimeFixture.day(5)),
        TimeFixture.event("ev_free", ""),
        TimeFixture.statement("st", #"{"text": "the sky is red"}"#)
    ]
    
    /// Mara is at the inn, in the town, at hour 12 of day 1 and at the keep on day 20; a route between them takes
    /// three days. Events lie on days 2 and 10, and one has no time.
    private static let whereabouts = [
        TimeFixture.calendar,
        mara,
        #"{"type": "entity", "id": "town", "kind": "place"}"#,
        #"{"type": "entity", "id": "inn", "kind": "place", "within": "town"}"#,
        #"{"type": "entity", "id": "keep", "kind": "place"}"#,
        #"{"type": "route", "id": "rt", "a": "inn", "b": "keep", "travel": {"day": 3}}"#,
        TimeFixture.event("ev_p", #"""
            "time": {"at": {"year": 1, "month": 1, "day": 1, "hour": 12}}, "place": "inn",
            "participants": [{"entity": "mara"}]
            """#),
        TimeFixture.event("ev_r", #"\#(TimeFixture.day(20)), "place": "keep", "participants": [{"entity": "mara"}]"#),
        TimeFixture.event("ev_q", TimeFixture.day(2)),
        TimeFixture.event("ev_far", TimeFixture.day(10)),
        TimeFixture.event("ev_free", "")
    ]
    /// Mara is at the inn at hour 12 of day 1, and a route of three days between the inn and the keep holds in `br_b`
    /// alone. An event lies on day 2.
    private static let bridged = [
        TimeFixture.calendar,
        mara,
        #"{"type": "entity", "id": "inn", "kind": "place"}"#,
        #"{"type": "entity", "id": "keep", "kind": "place"}"#,
        #"{"type": "branch", "id": "br_a"}"#,
        #"{"type": "branch", "id": "br_b"}"#,
        #"{"type": "route", "id": "rt", "a": "inn", "b": "keep", "travel": {"day": 3}, "branches": ["br_b"]}"#,
        TimeFixture.event("ev_p", #"""
            "time": {"at": {"year": 1, "month": 1, "day": 1, "hour": 12}}, "place": "inn",
            "participants": [{"entity": "mara"}]
            """#),
        TimeFixture.event("ev_q", TimeFixture.day(2))
    ]
    /// Beside `whereabouts`, a carriage takes five days between the inn and the keep, and Mara comes to the keep by
    /// carriage on day 28. An event lies on day 25.
    private static let riding = whereabouts + [
        #"{"type": "route", "id": "rt_carriage", "a": "inn", "b": "keep", "travel": {"day": 5}, "means": "carriage"}"#,
        TimeFixture.event("ev_ride", #"""
            \#(TimeFixture.day(28)),
            "effects": [{"kind": "location", "entity": "mara", "place": "keep", "means": "carriage"}]
            """#),
        TimeFixture.event("ev_s", TimeFixture.day(25))
    ]
    /// Beside `whereabouts`, Mara is taken to the keep by a spell on day 2. An event lies on day 3.
    private static let warping = whereabouts + [
        TimeFixture.event("ev_warp", #"""
            \#(TimeFixture.day(2)),
            "effects": [{"kind": "location", "entity": "mara", "place": "keep", "way": "a spell"}]
            """#),
        TimeFixture.event("ev_after", TimeFixture.day(3))
    ]
    /// A house built in year 1 and burned in year 3, a room in it, and events in years 2 and 5 and of no time.
    private static let burned = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "house", "kind": "place"}"#,
        #"{"type": "entity", "id": "room", "kind": "place", "within": "house"}"#,
        TimeFixture.event("ev_build", #"\#(TimeFixture.year(1)), "effects": [{"kind": "exists", "entity": "house"}]"#),
        TimeFixture.event(
            "ev_fire",
            #"\#(TimeFixture.year(3)), "effects": [{"kind": "exists", "entity": "house", "ends": true}]"#
        ),
        TimeFixture.event("ev_mid", TimeFixture.year(2)),
        TimeFixture.event("ev_late", TimeFixture.year(5)),
        TimeFixture.event("ev_free", "")
    ]
    
    /// Mara takes part in a poisoning in year 2 and forgets it in year 6; Kael learns that x in year 3 and is told of
    /// the poisoning by Mara in year 4. Plain events lie in years 1, 3, 5 and 7, and one has no time.
    private static let knowing = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person"}"#,
        mara,
        TimeFixture.event("ev_early", TimeFixture.year(1)),
        TimeFixture.event("ev_poison", #"\#(TimeFixture.year(2)), "participants": [{"entity": "mara"}]"#),
        TimeFixture.event("ev_mid", TimeFixture.year(3)),
        TimeFixture.event(
            "ev_rumor",
            #"\#(TimeFixture.year(3)), "effects": [{"kind": "learns", "entity": "kael", "that": {"text": "x"}}]"#
        ),
        TimeFixture.event("ev_tell", #"""
            \#(TimeFixture.year(4)),
            "effects": [{"kind": "learns", "entity": "kael", "of": "ev_poison", "from": "mara"}]
            """#),
        TimeFixture.event("ev_late", TimeFixture.year(5)),
        TimeFixture.event(
            "ev_forget",
            #"""
            \#(TimeFixture.year(6)),
            "effects": [{"kind": "learns", "entity": "mara", "of": "ev_poison", "ends": true}]
            """#
        ),
        TimeFixture.event("ev_after", TimeFixture.year(7)),
        TimeFixture.event("ev_free", "")
    ]
    private static let didPoison = #"{"did": {"entity": "mara", "event": "ev_poison"}}"#
    /// The knowing world, where Kael uses in year 5 that Mara poisoned, which he knows from the telling of year 4.
    private static let boasting = knowing + [
        TimeFixture.event("ev_boast", #"\#(TimeFixture.year(5)), "uses": [{"entity": "kael", "that": \#(didPoison)}]"#)
    ]
    /// Kael comes to believe x in year 2 and gives it up in year 4; Mara has no belief recorded. Plain events lie in
    /// years 1, 3 and 5, and one has no time.
    private static let believing = [
        TimeFixture.calendar,
        #"{"type": "entity", "id": "kael", "kind": "person"}"#,
        mara,
        TimeFixture.event("ev_early", TimeFixture.year(1)),
        TimeFixture.event(
            "ev_omen",
            #"\#(TimeFixture.year(2)), "effects": [{"kind": "believes", "entity": "kael", "claim": {"text": "x"}}]"#
        ),
        TimeFixture.event("ev_mid", TimeFixture.year(3)),
        TimeFixture.event("ev_doubt", #"""
            \#(TimeFixture.year(4)),
            "effects": [{"kind": "believes", "entity": "kael", "claim": {"text": "x"}, "ends": true}]
            """#),
        TimeFixture.event("ev_after", TimeFixture.year(5)),
        TimeFixture.event("ev_free", "")
    ]
    
    /// Worlds, a proposition asked of them, and its truth.
    private static let readings: [([String], String, Truth)] = [
        (days, #"{"text": "x", "truth": true}"#, .true),
        (days, #"{"text": "x", "truth": false}"#, .false),
        (days, #"{"not": {"text": "x", "truth": false}}"#, .true),
        (days, #"{"text": "x"}"#, .open),
        (moods, #"{"text": "the sky is red"}"#, .true),
        (moods, #"{"not": {"text": "the sky is red"}}"#, .false),
        (days, #"{"when": {"point": "ev_b", "time": {"at": {"year": 1, "month": 1, "day": 3}}}}"#, .true),
        (days, #"{"when": {"point": "ev_b", "time": {"at": {"year": 1, "month": 1, "day": 4}}}}"#, .false),
        (days, #"{"when": {"point": "ev_free", "time": {"at": {"year": 1, "month": 1, "day": 4}}}}"#, .open),
        (days, #"{"not": {"when": {"point": "ev_b", "time": {"at": {"year": 1, "month": 1, "day": 4}}}}}"#, .true),
        (days, #"{"elapsed": {"from": "ev_a", "to": "ev_c", "value": {"day": 4}}}"#, .true),
        (days, #"{"elapsed": {"from": "ev_a", "to": "ev_c", "value": {"day": 3}}}"#, .false),
        (days, #"{"precedes": {"a": "ev_a", "b": "ev_c"}}"#, .true),
        (days, #"{"precedes": {"a": "ev_c", "b": "ev_a"}}"#, .false),
        (days, #"{"precedes": {"a": "ev_a", "b": "ev_free"}}"#, .open),
        (days, #"{"exists": {"entity": "mara", "at": "ev_c"}}"#, .true),
        (days, #"{"exists": {"entity": "mara", "at": "ev_a"}}"#, .false),
        (days, #"{"not": {"exists": {"entity": "mara", "at": "ev_a"}}}"#, .true),
        (days, #"{"exists": {"entity": "mara", "at": "ev_free"}}"#, .open),
        (days, #"{"age": {"entity": "mara", "value": 0, "at": "ev_c"}}"#, .true),
        (days, #"{"age": {"entity": "mara", "value": 1, "at": "ev_c"}}"#, .false),
        (days, #"{"age": {"entity": "mara", "value": 0, "at": "ev_a"}}"#, .false),
        (days, #"{"lived": {"entity": "mara", "from": "ev_b", "to": "ev_c", "value": {"day": 2}}}"#, .open),
        (days, #"{"lived": {"entity": "mara", "from": "ev_b", "to": "ev_c", "value": {"day": 5}}}"#, .false),
        (days, #"{"in": "br", "holds": {"precedes": {"a": "ev_a", "b": "ev_c"}}}"#, .true),
        (days, #"{"in": "br", "holds": {"not": {"precedes": {"a": "ev_a", "b": "ev_c"}}}}"#, .false),
        (moods, #"{"did": {"event": "ev_c"}}"#, .true),
        (moods, #"{"did": {"entity": "mara", "event": "ev_a"}}"#, .true),
        (moods, #"{"did": {"entity": "mara", "event": "ev_a", "role": "guest"}}"#, .false),
        (moods, #"{"not": {"did": {"entity": "mara", "event": "ev_c"}}}"#, .true),
        (moods, #"{"says": {"entity": "mara", "that": {"text": "x"}, "event": "ev_a"}}"#, .true),
        (moods, #"{"says": {"entity": "mara", "that": {"text": "y"}, "event": "ev_a"}}"#, .false),
        (days, #"{"says": {"entity": "mara", "stage": "ev_b", "that": {"text": "x"}, "event": "ev_c"}}"#, .true),
        (days, #"{"says": {"entity": "mara", "stage": "ev_b", "that": {"text": "x"}, "event": "ev_a"}}"#, .false),
        (traveller, #"{"did": {"entity": "mara", "stage": "ev_birth", "event": "ev_early"}}"#, .true),
        (traveller, #"{"did": {"entity": "mara", "stage": "ev_arrive", "event": "ev_early"}}"#, .false),
        (traveller, #"{"did": {"entity": "mara", "stage": "ev_arrive", "event": "ev_late"}}"#, .open),
        (traveller, #"{"not": {"did": {"entity": "mara", "stage": "ev_arrive", "event": "ev_late"}}}"#, .open),
        (moods, mood("angry", at: #""ev_c""#), .true),
        (moods, mood("angry", at: #""ev_a""#), .false),
        (moods, mood("calm", at: #""ev_a""#), .true),
        (moods, #"{"not": \#(mood("calm", at: #""ev_c""#))}"#, .true),
        (moods, mood("angry", at: #""ev_free""#), .open),
        (moods, mood("angry", at: #"{"at": {"year": 1, "month": 1, "day": 2}}"#), .false),
        (days, mood("angry", at: #""ev_c""#), .open),
        // Failing at every instant of a partial date is not read, so no history is known where it holds.
        (days, #"{"not": \#(mood("angry", at: #"{"at": {"month": 1, "day": 4}}"#))}"#, .undecided),
        (traveller, #"{"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_late"}"#, .true),
        (traveller, #"{"fluent": \#(moodFluent("angry")), "stage": "ev_birth", "at": "ev_early"}"#, .open),
        // The later stage does not hold year 3, so a fluent read through it is false there.
        (traveller, #"{"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_early"}"#, .false),
        (traveller, #"{"not": {"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_early"}}"#, .true),
        (whereabouts, located("inn", at: #""ev_p""#), .true),
        (whereabouts, located("town", at: #""ev_p""#), .true),
        (whereabouts, located("keep", at: #""ev_p""#), .false),
        (whereabouts, #"{"not": \#(located("keep", at: #""ev_p""#))}"#, .true),
        (whereabouts, #"{"not": \#(located("town", at: #""ev_p""#))}"#, .false),
        (whereabouts, located("keep", at: #""ev_q""#), .false),
        (whereabouts, located("town", at: #""ev_r""#), .false),
        (whereabouts, located("keep", at: #""ev_far""#), .open),
        (whereabouts, located("inn", at: #""ev_far""#), .open),
        (whereabouts, located("inn", at: #""ev_free""#), .open),
        // Whether the trip to the ride has the carriage's five days or the route's three is not read, so day 25, four
        // days before it, is undecided.
        (riding, located("inn", at: #""ev_s""#), .undecided),
        (riding, located("inn", at: #""ev_far""#), .open),
        // The spell explains how she left the inn, so the inn bounds nothing after it, while the keep it put her in
        // does.
        (warping, located("keep", at: #""ev_after""#), .open),
        (warping, #"{"not": \#(located("keep", at: #""ev_after""#))}"#, .open),
        (warping, located("inn", at: #""ev_after""#), .false),
        (whereabouts, located("keep", at: #"{"at": {"year": 1, "month": 1, "day": 1}}"#), .false),
        (whereabouts, located("inn", at: #"{"at": {"year": 1, "month": 1, "day": 1}}"#), .true),
        (burned, #"{"exists": {"entity": "room", "at": "ev_mid"}}"#, .true),
        (burned, #"{"exists": {"entity": "room", "at": "ev_late"}}"#, .false),
        (burned, #"{"not": {"exists": {"entity": "room", "at": "ev_late"}}}"#, .true),
        (burned, #"{"exists": {"entity": "room", "at": "ev_free"}}"#, .open),
        (knowing, knows("mara", event: "ev_poison", at: "ev_mid"), .true),
        (knowing, knows("mara", event: "ev_poison", at: "ev_after"), .false),
        (knowing, #"{"not": \#(knows("mara", event: "ev_poison", at: "ev_after"))}"#, .true),
        (knowing, knows("kael", event: "ev_poison", at: "ev_late"), .true),
        (knowing, knows("kael", event: "ev_poison", at: "ev_mid"), .open),
        (knowing, knows("kael", event: "ev_poison", at: "ev_early"), .false),
        (knowing, #"{"not": \#(knows("kael", event: "ev_poison", at: "ev_early"))}"#, .true),
        (knowing, knows("kael", event: "ev_poison", at: "ev_free"), .open),
        (knowing, knows("kael", that: didPoison, at: "ev_late"), .true),
        (boasting, knows("kael", event: "ev_poison", at: "ev_mid"), .open),
        (knowing, knows("kael", that: didPoison, at: "ev_early"), .false),
        (knowing, knows("mara", that: didPoison, at: "ev_after"), .open),
        (knowing, knows("kael", that: #"{"text": "x"}"#, at: "ev_late"), .true),
        (knowing, knows("kael", that: #"{"text": "x"}"#, at: "ev_early"), .open),
        (knowing, knows("kael", that: #"{"text": "y"}"#, at: "ev_late"), .open),
        (knowing, knows("kael", that: #"{"not": {"text": "x"}}"#, at: "ev_late"), .false),
        (knowing, #"{"not": \#(knows("kael", that: #"{"text": "x"}"#, at: "ev_late"))}"#, .false),
        (traveller, knows("mara", stage: "ev_arrive", event: "ev_early", at: "ev_late"), .true),
        (traveller, knows("mara", stage: "ev_arrive", event: "ev_early", at: "ev_early"), .false),
        (believing, believes("kael", "x", at: "ev_mid"), .true),
        (believing, believes("kael", "x", at: "ev_after"), .false),
        (believing, #"{"not": \#(believes("kael", "x", at: "ev_after"))}"#, .true),
        (believing, #"{"not": \#(believes("kael", "x", at: "ev_mid"))}"#, .false),
        (believing, believes("kael", "x", at: "ev_early"), .open),
        (believing, believes("kael", "x", at: "ev_free"), .open),
        (believing, believes("kael", "y", at: "ev_mid"), .open),
        (believing, believes("mara", "x", at: "ev_mid"), .open),
        (believing, #"{"knows": {"entity": "kael", "that": {"text": "x"}, "at": "ev_mid"}}"#, .open),
        (
            traveller,
            #"{"believes": {"entity": "mara", "stage": "ev_arrive", "that": {"text": "x"}, "at": "ev_early"}}"#,
            .false
        ),
        (knowing, somebody(knows: #""event": "ev_poison""#, except: nil, at: "ev_mid"), .true),
        (knowing, somebody(knows: #""event": "ev_poison""#, except: nil, at: "ev_early"), .false),
        (knowing, #"{"not": \#(somebody(knows: #""event": "ev_poison""#, except: nil, at: "ev_early"))}"#, .true),
        (knowing, somebody(knows: #""event": "ev_poison""#, except: #"["mara"]"#, at: "ev_mid"), .open),
        (knowing, somebody(knows: #""event": "ev_poison""#, except: #"["mara"]"#, at: "ev_late"), .true),
        (knowing, somebody(knows: #""event": "ev_poison""#, except: #"["kael"]"#, at: "ev_after"), .false),
        (knowing, somebody(knows: #""that": \#(didPoison)"#, except: nil, at: "ev_mid"), .true),
        (knowing, somebody(knows: #""that": {"text": "x"}"#, except: #"["kael"]"#, at: "ev_late"), .open),
        (believing, somebody(believes: "x", except: nil, at: "ev_mid"), .true),
        (believing, somebody(believes: "x", except: nil, at: "ev_after"), .open),
        (believing, somebody(believes: "x", except: #"["mara"]"#, at: "ev_after"), .false),
        (believing, #"{"not": \#(somebody(believes: "x", except: #"["mara"]"#, at: "ev_after"))}"#, .true),
        (believing, somebody(believes: "x", except: #"["kael"]"#, at: "ev_mid"), .open)
    ]
    
    /// Propositions read in one branch of `crossing`, or in the one branch of a world without branches.
    private static let branchReadings: [([String], String, String?, Truth)] = [
        (crossing, #"{"did": {"event": "ev_depart"}}"#, "br_a", .true),
        (crossing, #"{"did": {"event": "ev_depart"}}"#, "br_b", .false),
        (crossing, #"{"not": {"did": {"event": "ev_depart"}}}"#, "br_b", .true),
        (crossing, #"{"in": "br_a", "holds": {"did": {"event": "ev_depart"}}}"#, "br_b", .true),
        (crossing, #"{"in": "br_b", "holds": {"did": {"event": "ev_depart"}}}"#, "br_a", .false),
        // Along her predecessor, read in `br_a`, she is 30 at her arrival and 32 two and a half years later.
        (crossing, age(32, stage: "ev_arrive", at: "ev_q"), "br_b", .true),
        (crossing, age(33, stage: "ev_arrive", at: "ev_q"), "br_b", .false),
        (crossing, age(32, stage: "ev_arrive", at: "ev_q"), "br_a", .false),
        (crossing, age(39, stage: "ev_birth", at: "ev_x"), "br_b", .true),
        (crossing, age(39, stage: "ev_birth", at: "ev_x"), "br_a", .false),
        (crossing, #"{"exists": {"entity": "mara", "at": "ev_x"}}"#, "br_a", .false),
        (crossing, #"{"exists": {"entity": "mara", "at": "ev_x"}}"#, "br_b", .true),
        // The regressor knows in the second loop what he took part in in the first; the girl knows it only there.
        (loops, knows("kai", stage: "ev_wake", event: "ev_fall", at: "ev_late"), "l2", .true),
        (loops, knows("ana", event: "ev_fall", at: "ev_late"), "l1", .true),
        (loops, knows("ana", event: "ev_fall", at: "ev_late"), "l2", .false),
        // The woman who came back knows the funeral of the branch she left, along her predecessor.
        (lines, knows("mara", stage: "ev_arrive", event: "ev_funeral", at: "ev_q"), "br_b", .true),
        (lines, knows("mara", stage: "ev_birth", event: "ev_funeral", at: "ev_x"), "br_b", .false),
        // The friend who stayed has no way to the departure, and no instant of knowing it, in `br_b`.
        (lines, knows("kael", event: "ev_depart", at: "ev_x"), "br_b", .false),
        (lines, knows("kael", event: "ev_depart", at: "ev_x"), "br_a", .open),
        (lines, #"{"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_q"}"#, "br_b", .true),
        // The stage begun on her arrival is not in `br_a`, so nothing holds of it there.
        (lines, #"{"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_q"}"#, "br_a", .false),
        (lines, #"{"not": {"fluent": \#(moodFluent("angry")), "stage": "ev_arrive", "at": "ev_q"}}"#, "br_a", .true),
        (lines, knows("mara", stage: "ev_arrive", event: "ev_funeral", at: "ev_q"), "br_a", .false),
        (
            lines,
            #"{"believes": {"entity": "mara", "stage": "ev_arrive", "that": {"text": "x"}, "at": "ev_q"}}"#,
            "br_b",
            .true
        ),
        (lines, #"{"text": "rain"}"#, "br_a", .true),
        (lines, #"{"text": "rain"}"#, "br_b", .false),
        (lines, #"{"located": {"entity": "mara", "place": "inn", "at": "ev_funeral"}}"#, "br_a", .true),
        (lines, #"{"located": {"entity": "mara", "place": "inn", "at": "ev_funeral"}}"#, "br_b", .open),
        // Only in `br_b` does a route keep her from the keep a day after the inn.
        (bridged, located("keep", at: #""ev_q""#), "br_a", .open),
        (bridged, located("keep", at: #""ev_q""#), "br_b", .false),
        (moods, #"{"did": {"entity": "mara", "event": "ev_a"}}"#, nil, .true),
        (moods, #"{"did": {"entity": "mara", "event": "ev_b"}}"#, nil, .false)
    ]
    
    /// The outcomes of the searches where the proposition holds and where it fails, and the truth they give.
    private static let outcomes: [(SearchOutcome, SearchOutcome, Truth)] = [
        (.found, .empty, .true),
        (.cut, .empty, .true),
        (.empty, .found, .false),
        (.empty, .cut, .false),
        (.found, .found, .open),
        (.found, .cut, .undecided),
        (.cut, .found, .undecided),
        (.cut, .cut, .undecided),
        (.unconfirmed, .empty, .true),
        (.empty, .unconfirmed, .false),
        (.found, .unconfirmed, .undecided),
        (.unconfirmed, .found, .undecided),
        (.empty, .empty, .undecided)
    ]
    
    private let fixture = TimeFixture()
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("a proposition is true, false or open across the histories the records allow", arguments: readings)
    func readsTruth(records: [String], proposition: String, truth: Truth) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition))
        
        // Then
        #expect(read == truth)
    }
    
    @Test("a proposition read in one branch is true, false or open across the histories of that branch",
          arguments: branchReadings)
    func readsTruthInBranch(records: [String], proposition: String, branch: String?, truth: Truth) throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(records)).supervaluation()
        
        // When
        let read = sut.truth(of: try fixture.proposition(proposition), in: branch)
        
        // Then
        #expect(read == truth)
    }
    
    @Test("two text propositions of one string read one choice, which a statement fixes")
    func sharesTextChoice() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon([
            Self.mara,
            TimeFixture.statement("st_a", #"{"text": "x"}"#),
            TimeFixture.statement("st_b", #"{"not": {"text": "y"}}"#)
        ])).supervaluation()
        
        // When
        let truths = try [#"{"text": "x"}"#, #"{"text": "y"}"#, #"{"text": "z"}"#].map { text in
            sut.truth(of: try fixture.proposition(text))
        }
        
        // Then
        #expect(truths == [.true, .false, .open])
    }
    
    @Test("two located propositions at one anchor read one position, which a statement fixes")
    func sharesPosition() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(Self.whereabouts + [
            TimeFixture.statement("st", Self.located("keep", at: #""ev_far""#))
        ])).supervaluation()
        
        // When
        let truths = try ["keep", "inn", "town"].map { place in
            sut.truth(of: try fixture.proposition(Self.located(place, at: #""ev_far""#)))
        }
        
        // Then
        #expect(truths == [.true, .false, .false])
    }
    
    @Test("a side whose search is cut leaves the truth undecided, which visits enough decide")
    func undecidedWhereCut() throws {
        // Given
        let canon = try fixture.canon(Self.days)
        let sut = TimeStage(canon: canon, visitLimit: 1).supervaluation()
        let decided = TimeStage(canon: canon).supervaluation()
        let proposition = try fixture.proposition(
            #"{"when": {"point": "ev_free", "time": {"at": {"year": 1, "month": 1, "day": 4}}}}"#
        )
        
        // When
        let truths = [sut.truth(of: proposition), decided.truth(of: proposition)]
        
        // Then
        #expect(truths == [.undecided, .open])
    }
    
    @Test("a part holding what decides a truth decides it under a tight limit, and one without leaves it undecided")
    func decidesOverPart() throws {
        // Given
        let sut = TimeStage(canon: try fixture.canon(Self.days), visitLimit: 1).supervaluation()
        let proposition = try fixture.proposition(
            #"{"when": {"point": "ev_a", "time": {"at": {"year": 1, "month": 1, "day": 1}}}}"#
        )
        
        // When
        let truths = [
            sut.truth(of: proposition, in: "br", over: ["ev_a"]),
            sut.truth(of: proposition, in: "br", over: ["ev_b"])
        ]
        
        // Then
        #expect(truths == [.true, .undecided])
    }
    
    @Test("a truth is decided only where a side is left with none or both find a placement",
          arguments: Self.outcomes)
    func combinesOutcomes(holds: SearchOutcome, fails: SearchOutcome, truth: Truth) {
        // Given
        let sut = Truth.self
        
        // When
        let read = sut.init(holds: holds, fails: fails)
        
        // Then
        #expect(read == truth)
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func age(_ value: Int, stage: String, at anchor: String) -> String {
        #"{"age": {"entity": "mara", "stage": "\#(stage)", "value": \#(value), "at": "\#(anchor)"}}"#
    }
    
    private static func knows(_ entity: String, event: String, at anchor: String) -> String {
        #"{"knows": {"entity": "\#(entity)", "event": "\#(event)", "at": "\#(anchor)"}}"#
    }
    
    private static func knows(_ entity: String, stage: String, event: String, at anchor: String) -> String {
        #"{"knows": {"entity": "\#(entity)", "stage": "\#(stage)", "event": "\#(event)", "at": "\#(anchor)"}}"#
    }
    
    private static func knows(_ entity: String, that proposition: String, at anchor: String) -> String {
        #"{"knows": {"entity": "\#(entity)", "that": \#(proposition), "at": "\#(anchor)"}}"#
    }
    
    private static func believes(_ entity: String, _ text: String, at anchor: String) -> String {
        #"{"believes": {"entity": "\#(entity)", "that": {"text": "\#(text)"}, "at": "\#(anchor)"}}"#
    }
    
    /// A `knows` without an entity, of what `knowledge`, an `event` or `that` field, gives.
    private static func somebody(knows knowledge: String, except: String?, at anchor: String) -> String {
        let left = except.map { #", "except": \#($0)"# } ?? ""
        
        return #"{"knows": {\#(knowledge), "at": "\#(anchor)"\#(left)}}"#
    }
    
    private static func somebody(believes text: String, except: String?, at anchor: String) -> String {
        let left = except.map { #", "except": \#($0)"# } ?? ""
        
        return #"{"believes": {"that": {"text": "\#(text)"}, "at": "\#(anchor)"\#(left)}}"#
    }
    
    private static func moodFluent(_ value: String) -> String {
        #"{"attribute": {"entity": "mara", "key": "mood", "value": "\#(value)"}}"#
    }
    
    private static func located(_ place: String, at moment: String) -> String {
        #"{"located": {"entity": "mara", "place": "\#(place)", "at": \#(moment)}}"#
    }
    
    private static func mood(_ value: String, at moment: String) -> String {
        #"{"fluent": \#(moodFluent(value)), "at": \#(moment)}"#
    }
}
