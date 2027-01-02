# AKASHA-5: Entities, events and fluents

Status: draft

## Summary

A world's records are mostly entities, the people, places, things and groups in it, and events, what happened to them. This spec gives both types whole, the effects an event has, and what holds over a stretch of time: what an entity's attribute is, and how two entities are related, such as which group one belongs to. Each of these is a **fluent**, as in the event calculus: an effect of an event starts or ends it, and whether it holds at a given time is computed from the history, true, false or open like any other proposition. An effect that starts a fluent may say how long it lasts when no other change stops it. The spec also gives the two record types that hold the author's words without Akasha reading them, a rule of the world and an open question, and the record that names a branch, one course of the world's history ([AKASHA-9](../AKASHA-9/SPEC.md)).

## Motivation

[AKASHA-1](../AKASHA-1/SPEC.md) leaves what each record type holds to the spec that introduces it, and the entity and the event have had no such spec: their fields were read piecemeal, time by [AKASHA-8](../AKASHA-8/SPEC.md), knowledge by [AKASHA-4](../AKASHA-4/SPEC.md) and place by [AKASHA-11](../AKASHA-11/SPEC.md). Two implementations would disagree on what an entity may hold, when an effect takes hold, and what a record with an unknown field means.

Things that hold for a while are everywhere in a world's history: a steward who is dismissed, a guard captain who was once a thief, a duchess from the day she succeeded, a person counted as a Hassari. Where one can say when such a thing began but not when it ended, "Meren was the baron's steward" stays true for good, and "Iska used to be a thief in Corvaine" goes into a summary where nothing can check it. What holds until an end needs the end recorded and its truth computed at each time, the same way an age is.

Some states end by themselves. A man who is insulted is angry for a week unless something calms him sooner, and a rumour is believed for a couple of days. Without a length, what an effect starts holds until a recorded change stops it, so the angry man stays angry for good unless the author invents an event, at a time they guess, that calms him. An exact end does not say it either: the anger that would last a week may end on the third day, when he is given an apology. What the records need is the author's length for that one effect, which a change the records hold can still cut short.

## Rules

### Entities

| field | value |
|---|---|
| `type` | `"entity"` |
| `id` | the record's id |
| `kind` | a string: what sort of entity it is, for people. Akasha reads one kind, `"place"` |
| `name` | optional string |
| `aliases` | optional array of strings |
| `within` | optional place id, the place that holds it until an event moves it ([AKASHA-11](../AKASHA-11/SPEC.md)). It is a field of a place alone: on an entity of another kind it is one its form does not give, `"extra"` |
| `attributes` | optional object from a key (string) to a value (any JSON value): values the entity has before any event changes them |
| `relations` | optional array of `{"relation": <string>, "b": <entity id>, "value"?: <any JSON value but null>}`: the entity is `relation` of `b`, with `value` where the entry gives one, the fluent `{"kind": "relation", "a": <the entity>, "relation", "b", "value"?}`, before any event changes it |

`name` and `aliases` are for finding the entity and Akasha computes nothing from them.

### Events

| field | value |
|---|---|
| `type` | `"event"` |
| `id` | the record's id |
| `summary` | a string: what happened, in the author's words |
| `place` | optional place id ([AKASHA-11](../AKASHA-11/SPEC.md)) |
| `participants` | optional array of participant entries (below) |
| `involves` | optional array of `{"entity": <entity id>, "stage"?: <event id>}` ([AKASHA-4](../AKASHA-4/SPEC.md)) |
| `time` | optional time ([AKASHA-8](../AKASHA-8/SPEC.md)) |
| `duration` | optional span ([AKASHA-3](../AKASHA-3/SPEC.md)) |
| `end` | optional time ([AKASHA-8](../AKASHA-8/SPEC.md)) |
| `public` | optional, the value `true` and no other ([AKASHA-4](../AKASHA-4/SPEC.md)) |
| `others` | optional, the value `true` and no other: those present were more than `participants` lists, an incomplete list, and who else is left open ([AKASHA-2](../AKASHA-2/SPEC.md#truth)) |
| `uses` | optional array of `{"entity": <entity id>, "stage"?: <event id>, "of": <event id>}` or `{"entity": <entity id>, "stage"?: <event id>, "that": <proposition>}`, each entry holding exactly one of `of` and `that`, a proposition ([AKASHA-2](../AKASHA-2/SPEC.md)) ([AKASHA-4](../AKASHA-4/SPEC.md)) |
| `effects` | optional array of effects (below) |
| `occurrence_of` | optional id of a recurrence: this event is one of its occurrences (below), as iCalendar's `RECURRENCE-ID` names one |
| `branches` | optional array of branch ids, at least one and each once: the branches the event holds in ([AKASHA-9](../AKASHA-9/SPEC.md)) |

A **participant entry** is an object:

| field | value |
|---|---|
| `entity` | an entity id: the entity that takes part |
| `stage` | optional event id: the stage of the entity that takes part ([AKASHA-8](../AKASHA-8/SPEC.md)) |
| `role` | optional string ([AKASHA-4](../AKASHA-4/SPEC.md)) |
| `place` | optional place id ([AKASHA-11](../AKASHA-11/SPEC.md)) |
| `from` | optional anchor or time: where the entity's presence in the event begins, the event's start without it ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)) |
| `to` | optional anchor or time: where its presence ends, the event's end without it ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)) |
| `lived` | optional span: how much of its own time the entity lives over its presence, instead of the presence's length ([AKASHA-8](../AKASHA-8/SPEC.md)) |
| `knows` | optional, the value `false` and no other: taking part is not a way of knowing the event ([AKASHA-4](../AKASHA-4/SPEC.md)) |

One entity may have more than one entry in an event's `participants`, each its own presence: one who leaves a meeting for an hour and comes back has two.

### Effects

An effect is an object with a `kind`:

| kind | fields | spec |
|---|---|---|
| `exists` | `entity`, `ends` (optional `true`), `stage` (optional event id), `from` (optional event id or array of event ids), `lived` (optional span), in the three forms [AKASHA-8](../AKASHA-8/SPEC.md) gives | [AKASHA-8](../AKASHA-8/SPEC.md) |
| `attribute` | `entity`, `key` (string), `value` (any JSON value, `null` for none), `lasts` (an optional span, [AKASHA-3](../AKASHA-3/SPEC.md#spans)) | this spec |
| `relation` | `a` and `b` (each an entity id), `relation` (string), `value` (optional, any JSON value but `null`), `ends` (optional `true`), and `lasts` (an optional span) only without `ends` | this spec |
| `location` | `entity`, `place` (a place id), at most one of `way` and `means` (each an optional string) | [AKASHA-11](../AKASHA-11/SPEC.md) |
| `learns` | `entity`, exactly one of `of` (an event id or an event selector) and `that` (a proposition, [AKASHA-2](../AKASHA-2/SPEC.md)), at most one of `from` (an entity reference) and `ends` (`true`), each optional, and `way` (an optional string) and `lasts` (an optional span) only without `ends` | [AKASHA-4](../AKASHA-4/SPEC.md) |
| `says` | `entity`, `to` (optional array of entity references), `that` (a proposition) | [AKASHA-2](../AKASHA-2/SPEC.md) |
| `believes` | `entity`, `that` (a proposition), `ends` (optional `true`), and `lasts` (an optional span) only without `ends` | [AKASHA-2](../AKASHA-2/SPEC.md) |

An effect's `entity`, an entity id, and a `relation` effect's `a`, is a reference to a stage of it ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)), and an effect may name the stage with `stage` (an event id) beside it, an `exists` effect only in the form that allows it. A group an entity belongs to is the `b` of a `relation`, under a name the author gives it. A relation's `value`, on an effect, an entity's `relations` entry or a fluent, says how `a` is `relation` of `b`, as an attribute's `value` says what its key is; a `value` that is `null` refuses at the shape phase, since a relation that stops holding is written with `ends`.

An **entity reference**, the `from` of a `learns` effect and each entry of a `says` effect's `to`, is an entity id, or `{"entity": <entity id>, "stage": <event id>}` to name the stage as every other reference to an entity may ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)).

An **event selector** is an object holding at least one of three fields, and no other:

```
{"entity"?: <entity id>, "place"?: <place id>, "during"?: <time>}
```

It picks the events that every field it holds picks, among the events that hold in the branch it is read in ([AKASHA-9](../AKASHA-9/SPEC.md)). `entity` picks every event that names the entity in an entry of its `participants` or `involves`, or in an effect, as its `entity`, `a`, `b`, `place` or `from` or in an entry of its `to`, by its id or in an entity reference. An id anywhere else in an effect, such as in a `value`, a `that` or a selector of its own, names it for no selector, and neither does a history that has the entity take part in an event with `others`. `place` picks every event with a place reference to a place the given place contains at an instant the reference holds: its `place` over the event, the `place` of an entry of its `participants` over the entry's presence, or the `place` of a `location` effect at the event's end ([AKASHA-11](../AKASHA-11/SPEC.md#event-fields-read-here)). `during` picks every event whose start the time allows ([AKASHA-8](../AKASHA-8/SPEC.md)). `place` and `during` pick an event by where it lies in a history, so they may pick it in some histories and not in others. A selector that holds none of the three has one reason, `"form"`, at the selector. What a `learns` effect's `of` knows by one is [AKASHA-4](../AKASHA-4/SPEC.md), and the questions that take one are [AKASHA-6](../AKASHA-6/SPEC.md#selection).

### Rules, open questions and branches

| type | fields | meaning |
|---|---|---|
| `rule` | `id`, `text` | a rule of the world in the author's words. Akasha does not read it |
| `question` | `id`, `question` (string), `about` (array of ids) | a question the author has left unanswered. Akasha lists it with the questions it derives |
| `branch` | `id`, `summary` (optional string) | a course the world's history takes ([AKASHA-9](../AKASHA-9/SPEC.md)) |

### Recurrences

A **recurrence** is something that happens again and again: a council that opens on the first day of every year, a report sent every week. Its occurrences are not records each; one is recorded as an event only when something is said about it.

| field | value |
|---|---|
| `type` | `"recurrence"` |
| `id` | the record's id |
| `summary` | a string: what recurs, in the author's words |
| `first` | a time ([AKASHA-8](../AKASHA-8/SPEC.md)): where the first occurrence starts, as iCalendar's `DTSTART` |
| `every` | a span: occurrence *k* lies where the span, each number times *k*, places after the first point (below), as iCalendar's `FREQ` and `INTERVAL` |
| `until` | optional anchor: no occurrence starts after it, as iCalendar's `UNTIL` |
| `branches` | optional array of branch ids, as for an event |

The recurrence's **first point** is a point of the history, placed by `first` as an event's `time` places its start. Each occurrence *k*, from 0, has a **window**, the instants where it may start. Occurrence 0's is where `first` places the first point. Occurrence *k*'s, for *k* from 1, is found from each form of `first` that names a granule of the span's calendar, of the span's unit or a unit after it: an `at` form or an offset form ([AKASHA-8](../AKASHA-8/SPEC.md)). From such a form it is the granule of the form's unit that the span, each number times *k* and with 0 for each unit after its finest down to the form's unit, places after the form's granule, or, where the form has a part list, that part list's window taken in that granule as the form takes it. Where several forms name such granules, the window is where all of theirs meet. Where none does, it is the granule of the span's unit that the span, each number times *k*, places after the one holding the first point. Where `every` is a range ([AKASHA-3](../AKASHA-3/SPEC.md#spans)), each number of `least` and of `most` is taken times *k*, and the window is where the granules from the one `least` so places to the one `most` so places, both included, give it.

An event with `occurrence_of` is an occurrence, and has the time constraint that its start lies in the window of some occurrence and, with `until`, not after `until`'s point. A batch that leaves no history refuses at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md). Which occurrence an event is, is not said: an author who says "the anniversary when he was ten" records the event with `occurrence_of` and an age statement, and Akasha finds where it can lie.

### Fields

An effect is held to the fields its kind gives as a record is to the fields its type gives, at the shape phase of [AKASHA-1](../AKASHA-1/SPEC.md). Every id a field holds refers to a record of the world, checked at the reference phase. Where a field is said to hold an entity id, a place id, an event id, the id of a recurrence or a branch id, the record it names is, in that order, a record of type `entity`, an entity of kind `place`, a record of type `event`, a record of type `recurrence` or a record of type `branch`; any other refuses at the reference phase. A `branches` that is empty or names one branch twice refuses at the shape phase.

### Fluents

A **fluent** is one of:

| form | holds when |
|---|---|
| `{"kind": "attribute", "entity", "key", "value"}` | the entity's attribute `key` has `value` |
| `{"kind": "relation", "a", "relation", "b", "value"?}` | `a` is `relation` of `b`, with `value` where it gives one, and with none where it gives none |

The `relation` fluents of one `a`, `relation` and `b` are told apart by their value, and the one without `value` is one more of them, as the `attribute` fluents of one entity and key are told apart by theirs. Of the fluents of one entity and key, or of one `a`, `relation` and `b`, at most one holds at an instant on one line of the entity's stages, by the changes below ([proof/PROOF.md](proof/PROOF.md#2-a-key-has-at-most-one-value-at-an-instant-on-one-line)).

A fluent of an entity is read in the entity's personal order ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time)): an `attribute` fluent in its `entity`'s and a `relation` fluent in its `a`'s. A fluent's **changes** are points at which it starts or stops holding, each at the end of its event in the stage the effect's reference means, or, where it means the entity out of world time, at the personal time [AKASHA-8](../AKASHA-8/SPEC.md#personal-time) gives there:

- An `attribute` effect of an entity and key starts, at the end of its event, the fluent with that value, and stops every fluent of that entity and key with a value not equal to it ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)).
- A `relation` effect starts the fluent it names at the end of its event, and stops every fluent of the same `a`, `relation` and `b` with a value not equal to it, the fluent without `value` among them where it has one; with `ends`, it stops the fluent it names there and no other. A world that never writes a relation's `value` has one fluent of each `a`, `relation` and `b`, which its `relations`, its `relation` effects and their lapses alone start and stop.
- The lapse of an `attribute` or `relation` effect with `lasts` stops the fluent the effect starts, where the lapse happens (Lapses).
- An entity's `attributes` start their fluents, and stop every fluent of that entity and key with a value not equal to theirs, before every point of world time. Its `relations` start their fluents, and stop every fluent of the same `a`, `relation` and `b` with another value, before every point of world time. These come before every point in its personal order too.

Two `attribute` or `relation` effects of one event that hold the same `stage`, or neither one, do not stop what the other starts. An `attribute` or `relation` effect refuses at the shape phase of [AKASHA-1](../AKASHA-1/SPEC.md) where an earlier effect of its event with the same `stage`, or neither holding one, names a fluent of the same entity and key, or of the same `a`, `relation` and `b`, and the two would leave a fluent one of them starts not holding at the end of the event: both start fluents, with values not equal (the fluent without `value` among them), and each stops the other; or one stops with `ends` the fluent the other starts. So does an entry of an entity's `relations` where an earlier entry has the same `relation` and `b` and another value, the lack of one among them, and a `learns` or `believes` effect where an earlier effect of its event of the same kind, with the same `stage` or neither holding one, has the same `entity` and the same `that`, or for `learns` the same `of` ([AKASHA-2](../AKASHA-2/SPEC.md#propositions)), and one of the two has `ends` and the other does not, which stops the knowing ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)) or the believing ([AKASHA-2](../AKASHA-2/SPEC.md#claims)) the other starts. Its reason is one, `"form"`, at the effect or the entry. Two starts of one value do not conflict, nor two starts of one knowing or believing, and neither does an `ends` beside a start of another value of its key, which stops that fluent too.

In one history, a fluent at an instant *t* is read at the personal time there of the stage the reference to its entity means, and *at or before t* and *after* below compare personal times. It is:

- `true` when it has a start at or before *t*, and no stop after that start and at or before *t*;
- `false` when it has a stop at or before *t*, and no start after that stop and at or before *t*;
- otherwise, where it has no change at or before *t*, the value the history gives it before its first change ([AKASHA-2](../AKASHA-2/SPEC.md#truth)), in a world with branches where its line begins ([AKASHA-9](../AKASHA-9/SPEC.md#personal-time-across-branches)), the event calculus's *Initially*. Of the `attribute` fluents of one entity and key, and of the `relation` fluents of one `a`, `relation` and `b`, a history makes at most one `true` before their first change, so a key has at most one value there, as at every instant on one line, and a relation holds with at most one value.

A start and a stop of one fluent at the same personal time leave it stopped.

In one history the proposition `{"fluent": <fluent>, "stage"?: <event id>, "at": <anchor or time>}` has, at an instant, the fluent's value there, `stage` naming the stage of the fluent's entity, or of its `a`, that the proposition is about: at an anchor's point, and over the instants a time allows as [AKASHA-8](../AKASHA-8/SPEC.md) gives. Its truth across histories, as a claim or a statement, is [AKASHA-2](../AKASHA-2/SPEC.md).

### Lapses

An `attribute` effect, and a `relation`, `believes` or `learns` effect without `ends`, may hold `lasts`, a span ([AKASHA-3](../AKASHA-3/SPEC.md#spans)): how long what the effect starts holds when no other change stops it. A `lasts` beside `ends` refuses at the shape phase (Effects). A `location` or `exists` effect holds no `lasts`.

An effect with `lasts` has a **lapse**, its expiry, a stop of what the effect starts: the fluent of an `attribute` or `relation` effect (Fluents), believing the claim of a `believes` effect ([AKASHA-2](../AKASHA-2/SPEC.md#claims)), and knowing each event or the proposition a `learns` effect is of ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)). In one history the lapse lies at a personal time: that of the effect's start, in the stage the start counts in, grown by a length the span lasts ([AKASHA-3](../AKASHA-3/SPEC.md#spans)), the history fixing which ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). It counts in that stage, and is read in the same personal order as the start ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time)). Its **point** is the first instant at which that stage has that personal time. Where the stage holds no such instant, as when it stops first, the lapse has no point, and is read in personal order alone.

For each fluent it stops, knowing and believing among them, a lapse **happens** when no change of that fluent other than a lapse, in the past of the stage the fluent is read in ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)), lies after the effect's start and at or before the lapse, and it is then a stop of that fluent there. Otherwise it changes nothing for that fluent there. So a stop before the lapse ends what the effect started at that stop, and after another start before the lapse the fluent holds for as long as that start gives, past the lapse or not ([proof/PROOF.md](proof/PROOF.md#4-only-the-last-starts-length-counts-and-after-a-lapse-the-key-has-no-value)). A lapse of an `attribute` effect stops the fluent with the effect's value and starts none, so after it the key has no value unless a change gives one; after a lapse of a `relation` effect the relation does not hold, with a value or without, unless a change starts it.

Two stages may so read one lapse otherwise. Of two bodies of one who divided while her hair was dyed, the one dyed again before the colour lapses keeps it, and the other loses it at the lapse. A question that lists the effect reads its lapse in no one stage, and asks whether it happens of the changes on the whole line of the stage the start counts in ([AKASHA-6](../AKASHA-6/SPEC.md#answers)), so there the lapse does not happen.

## Interactions

A fluent proposition is one more form of [AKASHA-2](../AKASHA-2/SPEC.md)'s propositions. A statement that holds one narrows the histories to those in which it is `true` ([AKASHA-2](../AKASHA-2/SPEC.md)), so a statement that a steward still served at the audience keeps his dismissal after it. Whereabouts, the fluent of where an entity is, keep their own rules in [AKASHA-11](../AKASHA-11/SPEC.md), because travel time bounds them. Knowing an event and holding a belief are started and stopped by effects as the fluents here are, a `learns` or `believes` effect with `lasts` has a lapse as an `attribute` or `relation` effect does (Lapses), and their rules are [AKASHA-4](../AKASHA-4/SPEC.md) and [AKASHA-2](../AKASHA-2/SPEC.md). Stages, the stage a reference means, and the personal time fluents are read in are [AKASHA-8](../AKASHA-8/SPEC.md). What a branch holds, and how fluents are read in each, is [AKASHA-9](../AKASHA-9/SPEC.md).

## Alternatives considered

**Four kinds of existence effect.** `born` and `died`, with a vanishing and a return beside them, would each start or stop a stage and compute nothing else. A kind of effect is given only where Akasha computes something of its own with it, and death and vanishing compute the same, the stage stops. What kind of ending it was is the event's `summary`, or an attribute. A traveller pulled back out of 2009 could then be said only as dead or as still there, and a battery made in 2040 could not light a fire in 2009.

**`member` as its own kind.** Earlier drafts had a `member` effect and fluent beside `relation`. It computed nothing a `relation` does not: a state of many values between an entity and a group, started and stopped by effects. It says nothing of its own: `{"kind": "relation", "a": <entity>, "relation": "member", "b": <group>}` says the same.

**Relations as static fields only.** That is what the records had before this spec. It cannot say when a relation ended, so a steward dismissed in one chapter stays steward in every answer after it.

**A period on the fluent (`from` and `until` anchors) instead of effects that start and stop it.** It says the same for one period, but a fluent that holds, stops and holds again needs a list of periods, and a period's end would be a second way to say what an event's effect already says. Starting and stopping by events is the event calculus's way, and it lets the event that ends a fluent carry everything else that happened then.

**A relation's value in its name.** Lia calling Kain "nunim" and then by name could be two relations, `calls_nunim` and `calls_name`. Then both may hold at once: starting `calls_name` stops nothing, the old name holds on until an `ends` the author must remember, and a statement that she calls him by name refuses at no record that starts "nunim" again. One relation with a value stops the old value by the rule an attribute has.

**The pair in an attribute's key.** `{"kind": "attribute", "entity": "lia", "key": "calls_kain", "value": "nunim"}` gives the one value per pair, but the other entity is then text in a key, not a reference: the reference phase does not check that Kain exists, a question about Kain does not find it, and an impact report does not list it as Kain's. A relation's `b` is an entity id.

**An attribute that holds several values at once.** Then a new value could not stop the old one, and "his trade became wanderer" would leave him a steward as well. A key with several values at once is said as relations instead.

**Every occurrence as its own event.** A yearly festival held since the year 1 would be hundreds of records nobody says anything about. A recurring thing (a weekly report, a yearly festival, a council, an anniversary) would go into a rule's text, where nothing can check the one occurrence a record speaks of.

**A law: a rule over a class of events that Akasha checks.** The laws an author writes for a world are of many kinds. Eight of them said what the forms of these specs now say: two calendars, an era, three recurrences, a gate open for a period, age counted in a people's calendar. Four were norms (a coming-of-age, a succession, a reputation, which calendar a people uses), one was a fact about a place (a planet's day of thirty standard hours), and one was a legend the story breaks: no one living comes back from the road through the dead, until the heroine does, and that is the secret of the first part. One held without exception and could have been checked: a jump drive that cannot jump again for ten days. A law needs a class of events it covers, which either reads the author's words (Akasha does not) or is a tag chosen for each event (a judgement made without the author). And a world may break its own laws, as worlds break physics, by the author's word. Akasha keeps what the records say coherent; it does not model the world the text describes. The one law found is said instance by instance with statements, which the author asks for where it matters.

**`lasts` as an exact length.** The lapse would always happen, and a stop before it would contradict it and refuse. A week's anger may end on the third day for a reason the story gives, and the length is the author's word for when the state ends if nothing ends it sooner, not a law of the world. A change the records hold comes before the lapse, as it comes before any later stop.

**`duration` as the field's name.** An event's `duration` is exact: the event's end lies as long after its start as the span lasts ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)). The length here is a default that a change overrides. Two meanings take two words, and a span already **lasts** a length ([AKASHA-3](../AKASHA-3/SPEC.md#spans)).

**A length with a least and a most of its own in `lasts`**, such as `{"least": {"hour": 1}, "most": {"hour": 3}}`. A span already has a range from its unit: `{"hour": 2}` lasts 2 hours to under 3, and `{"minute": 120}` 120 minutes to under 121, so the author says a length as precisely as they mean it by the unit they write it in. A length known only within bounds no unit gives, such as tens of millions of years, is met in offsets, durations and lived time as much as here, so it is a range of spans ([AKASHA-3](../AKASHA-3/SPEC.md#spans)), which every span position takes, and `lasts` has no bounds of its own.

**How long a kind of state lasts, held once for the world**, such as anger fading after a week. It is a rule over a class of effects, set aside as laws are (A law: a rule over a class of events that Akasha checks, above). `lasts` is said effect by effect.

**A fluent named by its key**, `{"attribute": {"entity", "key", "value"}}` and `{"relation": {"a", "relation", "b", "value"?}}`, as a proposition is named by its operator. Earlier drafts had this form. A fluent is the state an `attribute` or `relation` effect starts, and the effect already names that form with `kind`, so the one value had two shapes: an effect's and a fluent's. Propositions keep their keys, since they nest and the key is the operator; a fluent nests nothing.

**Closed world for fluents: a fluent with no start before *t* is false.** A missing record is not evidence ([AKASHA-4](../AKASHA-4/SPEC.md)). Before its first recorded start, a fluent may have held under a record not yet written.

**`claim` for what a `says` or `believes` effect holds.** The proposition is `that` in the `says` and `believes` propositions that read it ([AKASHA-2](../AKASHA-2/SPEC.md#propositions)) and in a `learns` effect, so a name of its own would give one thing two names. Whether a proposition is asserted is said by the effect's kind, a `learns` asserting it and a `says` or `believes` not, never by the field's name.

**An event selector of one field, `{"during": <time>}` or `{"involves": <id>}`.** An earlier draft had it, beside `timeline`'s own fields for the same picks. Its `involves` picked the events an entity is a participant of or involved in, a narrower set than `timeline`'s `entity`, so one word for "her events" meant two sets, and a `learns` could not be of the events at a place or of hers in a period. One selector, read the same wherever it is taken, gives every combination with one meaning for each field.

## Notes

**Note.** A statement that holds a fluent leaves only the histories in which it is `true` at the time: its last change at or before the time is a start, or it has no change there and the history gives it the value `true` before its first change. No start is needed, so a role whose beginning nobody recorded can still be stated. With more than one start or stop that is a choice between orderings, and an occurrence of a recurrence is a choice between windows: both are the disjunctions whose cost the Notes of [AKASHA-8](../AKASHA-8/SPEC.md) give.

**Note.** A rule of the world, such as a coming-of-age at fifteen, is kept as text and checks nothing. A world's rules are often norms its people keep or break, and an exception may be the story: a character who came of age a year early is not a contradiction. Where an author wants one instance of a rule held, a statement holds it ([AKASHA-2](../AKASHA-2/SPEC.md)): "ten days at least between these two jumps" is a statement that the second jump does not lie within nine days after the end of the first.

**Note.** Occurrence *k* is placed once from the first occurrence with the span multiplied by *k*, not again from occurrence *k* − 1, so a monthly recurrence from January 31 falls on the last day of each shorter month without carrying that day on: March 31, not March 28. java.time's `Period.multipliedBy` followed by one addition gives the same.

**Note.** A character's inner life is said with the forms there are. A thought that can be put as a proposition is a `believes` claim ([AKASHA-2](../AKASHA-2/SPEC.md)). A feeling or a state of mind that later scenes depend on, such as guilt or a grudge, is an `attribute` fluent, started and stopped by events. Akasha does not judge whether a feeling is plausible or what it caused. The words of a monologue stay in the work.

**Note.** Kain, insulted on day 1 at 09:00 by an event that sets his `mood` to `"angry"` with `"lasts": {"day": 7}`, is angry on day 2. `{"day": 7}` lasts at least seven days and less than eight, so the lapse lies from day 8 at 09:00 to before day 9 at 09:01. An apology on day 3 that sets `mood` to `"calm"` stops the anger there, and the lapse does not happen; `changes` shows the insult's start with its `lasts` and a lapse whose truth is `"false"` ([AKASHA-6](../AKASHA-6/SPEC.md#changes)). Without the apology, a second insult on day 5 at 09:00 with the same `lasts` is a start before the first lapse, so he is angry until the second lapse, from day 12 at 09:00 to before day 13 at 09:01. Without either, he is not angry from day 9 at 09:01 on, and `mood` has no value there. Whether an apology is enough to calm him is the author's to say.

**Note.** Lia calls Kain "nunim", and after a fight calls him by name: an event before the fight has the effect `{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "nunim"}`, and the fight the same with `"value": "name"`. After the fight `{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "nunim"}` is `false` and the fluent with `"name"` is `true`. A statement that she calls him by name at a later scene leaves only the histories in which no start of "nunim" lies between the fight and the scene, so a record that starts it there refuses at the time phase with the statement and the events that place it. Two relations named apart, `calls_nunim` and `calls_name`, would both hold there and nothing would refuse.

**Note.** A lapse does not bring back the period on the fluent set aside above: the start is still an event's effect and every other change is still an effect, and `lasts` adds only a stop that a change can come before.

**Note.** A lapse is one more point for each effect with `lasts`. Where no lived stretch lies between the start and the lapse in one stage, it is a difference bound from the start, at least the span's least length after it and less than its most; otherwise it is linked through personal time as a later stage's personal origin is (the Notes of [AKASHA-8](../AKASHA-8/SPEC.md)). Whether it happens rests on the order of the fluent's other changes, so a statement that reads a fluent with a lapse and another change that may lie on either side of it is a fluent with more than one change, one of the disjunctions whose cost the Notes of [AKASHA-8](../AKASHA-8/SPEC.md) give. A world without `lasts` has no lapses.

**Note.** How many occurrences of a recurrence lie between two points has no proposition yet. A line such as "the thirtieth festival" is then counted by the author.
