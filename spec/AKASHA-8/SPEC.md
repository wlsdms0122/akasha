# AKASHA-8: Points in world time

Status: draft

## Summary

An event's start and end are points in world time, and a record places a point the way the author said it: on a date, some number of calendar units before or after another point, or within a part such as a night, all counted on the world's calendars ([AKASHA-3](../AKASHA-3/SPEC.md)). Akasha turns these into constraints on the points. A history is one placement of every point that meets them all, and every date, age and interval Akasha answers is read off the histories that remain. An entity is in world time over its **stages**, which events start and stop, and its age and what it knows are read in its own **personal time**, which runs with world time except where the records say otherwise.

## Motivation

People say "on the fifth day of the funeral, at night", "a month later", "the summer she turned thirteen", "the Friday of the following week". Each of these is a position on the world's calendar, counted the way people count, not a span of seconds: "a month after January 31" is some day in February, and "ten years since" holds when the years differ by ten. If whoever writes the records turned such phrases into dates, they would compute (which the canon forbids them, by [README](../README.md)), and the relation would be lost: pin "the fifth day after the funeral" as July 21, and when the funeral moves, the night stays behind.

Nor does everything said of a time name a granule. "At night" and "in winter" say only which stretch of any day or year, and that is a position too, held with whatever else is known.

The calendar says what a date, a part and a span are, whatever the world counts. Where an event lies, how a record says it, and what a history is are the same in every world, so they are given here once, over any calendar.

An entity's own time is not always world time. A woman of 41 goes back to the night she was 9 and meets herself: one person twice at one instant, in two places, with two ages, acting in 2009 on what she learned in 2041. A woodcutter watches a game in a cave for sixty years and stands up two hours older, while the axe beside him has rotted. Akasha computes ages and who knows what, so it has to say whose time each is counted in. And one life need not stay one: a soul divides and its two halves come back together, a saint is in two places one night, and what each half knows and how long it has lived have to be said of that half until they are one again. Without that, the woman has to be split into several entities, and lines the story holds true of the one person are false of each.

## Rules

Instants, granules, dates, partial dates, windows, part lists and spans, and the granule a span places, are [AKASHA-3](../AKASHA-3/SPEC.md).

### Points

Each event has two **points**, its start and its end, and the end is not earlier than the start. The `from` and the `to` of a participant entry each place a point of the entry's own (Events in time), which no anchor names, and an effect with `lasts` has a point of its own where its lapse lies in world time ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)), which no anchor names either. An **anchor** names an event's point: `{"event": <id>, "point": "start" | "end"}`, both fields given, names either; an event id alone names the end as the anchor of an `after` form, and the start everywhere else: as the anchor of a `before` form, and where an anchor places a point at the event itself, such as a `from`, a `to`, an `until`, a proposition's `at` or `point` and a calendar's `start` (Time forms); and, in a question's input only, `{"mark": <name>}` names a mark's point ([AKASHA-6](../AKASHA-6/SPEC.md#marks)).

A **history** gives every point an instant, meeting every constraint the records make, and fixes what else the records leave open ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): a model of the records, a solution of their constraints. Branching-time logic's "history" is what Akasha calls a branch ([AKASHA-9](../AKASHA-9/SPEC.md)). Whether one exists is the time phase of [AKASHA-1](../AKASHA-1/SPEC.md).

### Ranges, lengths and ages

A point's **range**, a set of instants and not a range of spans ([AKASHA-3](../AKASHA-3/SPEC.md#spans)), which bounds a length, is where it lies over the histories the records allow, written as dates of the reference calendar ([AKASHA-3](../AKASHA-3/SPEC.md)) to its last unit:

```
range = {"earliest": <date> | null, "latest": <date> | null}
```

`earliest` is the granule holding the greatest instant no history places the point before. `latest` is the granule holding the least instant no history places it after, or, where no history places it at that instant, the granule that holds the instants just before it. Either is `null` where the point is unbounded on that side. An event's range is the range whose `earliest` is its start's and whose `latest` is its end's.

The **length** from one point to another is, in one history, the instant of the second less the instant of the first, and over the histories the records allow it is written as its bounds, counted in granules of the reference calendar's last unit:

```
length = {"least": <bound> | null, "most": <bound> | null}
bound  = {"value": <integer>, "strict": <boolean>}
```

`least` is the greatest integer no length is below and `most` the least integer no length is above, each `strict` when no history gives a length equal to it, and `null` where the length is unbounded on that side.

An entity's **ages** at an anchor's point, or at a time over every instant the time allows, are written `{"least": <integer> | null, "most": <integer> | null}`: the least and the most of its age there (Time in propositions), in the stage a reference to it means there (Stages and personal time), over the histories in which it has one, each `null` where unbounded on that side. Where there is no such history, it has no ages there, written `null`.

A range, a length or ages are exact: the narrowest granules and integers that hold what the histories the records allow give. In an output that reached a limit ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)) each is an outer bound instead: every history the records allow lies within it, and it may be wider than the exact one.

### Time forms

A record places a point with a **time**: one form, or an array of one or more forms that all hold.

| form | the point lies in |
|---|---|
| `{"at": <date>, "part"?: <part list>}` | a granule the date names, or the window of the part list in it |
| `{"after": <anchor>, "offset": <span>, "ordinal"?: true, "part"?: <part list>}` | the granule the span places after the one holding the anchor, or the window of the part list in it |
| `{"before": <anchor>, "offset": <span>, "ordinal"?: true, "part"?: <part list>}` | the same, placed before |
| `{"after": <anchor>}` | the instants after the anchor's point, strictly: the anchor is Allen's *before* what lies there, where `precedes` ([AKASHA-2](../AKASHA-2/SPEC.md#propositions)) is *before* or *meets* |
| `{"before": <anchor>}` | the instants before the anchor's point, strictly |
| `{"part": <part list>}` | the window of the part list in any granule of its unit: at night, in a spring tide, in winter |

A form places one point. An event whose `time` places both its points, with neither `duration` nor `end` (Events in time), and that is placed `after` or `before` another, lies wholly outside it, as the `after` and `before` of Allen's interval algebra: an event id alone names the end of the event it follows and the start of the event it precedes (Points), and the anchor's point is a strict bound of the forms without `offset`, so its instant is not in their window. `{"after": "ev_war"}` is after the war was over, and `{"after": {"event": "ev_war", "point": "start"}}` after it began. An offset form places a whole granule, which may hold the anchor's point: an offset of 0 is the granule that holds it. With `duration` or `end`, `time` places the start alone, so `{"before": "ev_war"}` with a `duration` begins before the war and may end after it began; ten days that end before it are `{"duration": {"day": 10}, "end": {"before": "ev_war"}}`.

With `ordinal`, the granule holding the anchor is counted as the first (inclusive counting), so the span's finest number is one less: "the fifth day of the funeral" is `{"after": {"event": "ev_funeral", "point": "start"}, "offset": {"day": 5}, "ordinal": true}`. `ordinal` with a finest number of 0 refuses at the shape phase.

An `offset` may be a range of spans ([AKASHA-3](../AKASHA-3/SPEC.md#spans)), and the point then lies in the granules it places after or before the one holding the anchor, from the one `least` places to the one `most` places, both included, or in the window of the part list in any one of them. With `ordinal` each span of the range is read as above, so the finest number of each is at least 1: "on the third to the fifth day of the funeral" is `{"after": {"event": "ev_funeral", "point": "start"}, "offset": {"least": {"day": 3}, "most": {"day": 5}}, "ordinal": true}`.

Granules *n* after or before another are counted in order, crossing their parents: the granule after December's last day is January 1 of the next year. An offset of 0 is the anchor's own granule, so `{"after": {"event": "ev_funeral", "point": "start"}, "offset": {"day": 0}, "part": "night"}` is the night of the day the funeral began.

The **form's granule** is, with `at`, the granule the date names, each one in turn where a partial date names many, and with `offset`, the granule the span places, each one in turn where a range places many. The form's **unit** is that granule's unit, the date's unit or the span's or the range's unit. A part form has neither: its list is of any unit, and its window lies in any granule of it.

A part list written without `calendar` is of the calendar [AKASHA-3](../AKASHA-3/SPEC.md#other-calendars) gives: that of its date with `at`, that of its span with `offset`, and the reference calendar in a part form. With `at` or `offset` its unit is the form's unit, and any other refuses at the shape phase.

With `at` or `offset`, a part list of another calendar may have a unit of that calendar none of whose granules is longer than the shortest granule of the form's unit; any other refuses at the shape phase, so a season of a year cannot narrow a day. Its window is the first window of the list, over the granules of its unit, that starts at or after the start of the form's granule, and it may reach past the form's granule, as a night reaches into the next day. So `{"at": {"calendar": "cal_lunar", "year": 1, "month": 8, "day": 15}, "part": {"calendar": "cal_court", "part": "night"}}`, where the lunar day begins at the court's midnight, is the court's night from 21:00 of that day into the next; and where the lunar day begins at the court's 18:00, the court's morning of that lunar day is the morning of the court day after, inside the lunar day.

**Note.** Offsets place calendar granules, not lengths, because that is how people count dates. "A month after January 31" is any day of February, and "the day after" a night at 23:00 is the next calendar day, an hour later or not. A writer who means a length says it in a smaller unit (`{"day": 30}`).

### Events in time

An event may have `time`, `duration` and `end`, each optional. Each puts its own constraint on the event's points, and constraints that no history meets together refuse at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md).

- `time` places the start.
- `duration`, a span: the end lies after the start by as long as the span lasts.
- `end`, a time: places the end.
- With `time` and neither of the others, the end is placed by the event's own `time`, as the start is. An event "on the night of the 14th" begins and ends in that night. An event only `after` another may end at any time after it begins. Each of the two points is placed on its own, so where the time names more than one granule or window, as a partial date, a part form or a range of spans does, they may lie in different ones: an event only "in the seventh month" may begin in one year's and end in another's. That they lie in one is said with an `end` at an offset of 0 from the event's own start.
- What no field places is unbounded but for the other constraints of the records: an event without `time` lies wherever they allow.

A participant entry ([AKASHA-5](../AKASHA-5/SPEC.md#events)) puts its entity in a stretch of its event, the entry's **presence**. Its `from` places the presence's start and its `to` its end, an anchor at the anchor's point and a time as an event's `time` places its start; without `from` the presence starts at the event's start, and without `to` it ends at the event's end. The event's start, the presence's start, the presence's end and the event's end lie in that order. Each of these is a time constraint.

### Stages and personal time

An `exists` effect ([AKASHA-5](../AKASHA-5/SPEC.md)) starts or stops its entity's being in world time. It has one of three forms:

| form | it is | at |
|---|---|---|
| `{"kind": "exists", "entity": <id>}` | the **start** of the entity's first stage: a birth, a making, a founding | the start of its event |
| `{"kind": "exists", "entity": <id>, "ends": true, "stage"?: <event id>}` | a **stop**: the stage it belongs to (below) ends there: a death, a vanishing, a departure | the end of its event |
| `{"kind": "exists", "entity": <id>, "from": <event id> \| [<event id>], "lived"?: <span>}` | the **start** of a later stage, which continues the entity's personal time from the stop of the entity that each event `from` names holds | the start of its event |

An `exists` effect that holds `ends` with `from` or `lived`, or `stage` without `ends`, refuses at the shape phase. An entity has at most one start of a first stage, and one event holds at most one start of it, as a stage is named by the event of its start; more refuse at the shape phase, and so does a `from` that is an empty array or names one event twice. An event that `from` names holds exactly one stop of the entity; any other refuses at the reference phase.

A **stage** of an entity, a temporal part in Lewis's sense, is a stretch of world time in which the entity is in the world, from a start to the end of the event of its stop, both included. A first stage whose start is not recorded reaches back without end, and a stage with no stop reaches on without end, so an entity with no `exists` effect has one stage, the whole of world time. A stage **holds** an instant inside it, and an event or a presence that lies inside it: its start is not before the stage's start, and its end is not after the stage's stop. An entity **exists** at an instant when a stage of it holds the instant.

In each history every stop belongs to one stage that holds the end of its event: the stage its `stage` names, or else one the history picks. A stage has at most one stop, so two stops of an entity in one event, as when both bodies of one who divided die together, belong to two stages. A stage **continues** the stages whose stops its start is `from`, and the stages of an entity form a **graph**: each stage but the first continues one or more others, and none continues itself through any number of starts. Several stages may continue one stop, a **split**, as a soul divides or a saint is in two places one night, and one stage may continue several, a **merge**, as the two come back together. Each of these is a time constraint, made by the starts and the stops it reads, and a batch that leaves no history refuses at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md). A stop that no `from` names ends its stage's course: no stage continues the entity's own time past it, as at a death, or at a vanishing until a start `from` it is recorded.

A stage's **line** is the stages it continues through any number of starts, itself, and the stages that continue it through any number of starts. Two stages after a split, neither of which continues the other, are not on each other's line: each goes on from what they shared, and neither knows what only the other came to know until a merge. A stage's **past** is the stages it continues through any number of starts, and itself.

In a world with branches, stages, their stops and the graph are read in each branch, a stage may be continued `from` a stop in another branch, and a first stage whose start is not recorded is in world time only where no branch records one: [AKASHA-9](../AKASHA-9/SPEC.md#stages-across-branches).

### References to an entity

A record that names an entity at an event or at an instant means one of its stages: an entry of an event's `participants`, `involves` or `uses`, an effect's `entity`, a `relation` effect's `a`, a `learns` effect's `from` and an entry of a `says` effect's `to` ([AKASHA-5](../AKASHA-5/SPEC.md)), and the entity of a proposition ([AKASHA-2](../AKASHA-2/SPEC.md)). A place named as where an event happens or where an entity is put is a reference to the place, as [AKASHA-11](../AKASHA-11/SPEC.md#event-fields-read-here) gives. Such a **reference** may hold `"stage": <event id>` (in a `learns` effect's `from` and a `says` effect's `to`, an object `{"entity", "stage"}` in place of the id), and then means the stage the start in that event begins; an event that holds no start of the entity refuses at the reference phase.

Each reference is **read at** a point, or over a presence:

| reference | read at |
|---|---|
| an entry of `participants` | its presence |
| an effect's `entity`, a `relation` effect's `a` | the end of the event |
| an entry of `uses`, a `learns` effect's `from` | the point of the way it gives ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)) |
| a proposition's or a question's | the instant the proposition is read at |

An entry of `involves` and one of a `says` effect's `to` are read at none: no rule asks which stage they mean. A reference without `stage` means:

- in an event that holds exactly one start or stop of the entity, the stage it begins or ends, as if `stage` named it;
- otherwise, a stage that holds what the reference is read at; where more than one does, each history picks one, for a proposition or a question one at each instant whatever is read there ([AKASHA-2](../AKASHA-2/SPEC.md#truth));
- where none does, the entity out of world time there.

So an effect is of the one who is there as it happens: where she comes back in the middle of a fair that dyes her hair, the dye is on the one who came back. The stage an entry of `participants` means holds the entry's presence, and the stage of a `location` effect holds the end of its event ([AKASHA-11](../AKASHA-11/SPEC.md)): an entity takes part in an event, and is put at a place, only while it exists. Each of these is a time constraint. Each entry is a reference of its own, so two entries of one entity in one event may mean one stage, as for one who leaves and comes back, or two, as for a traveller who meets her younger self; where no `stage` says which, and the event does not hold exactly one start or stop of her, which both would then mean, each history picks.

### Personal time

In a history, each stage has a **personal time**, Lewis's term, at each instant it holds, a real number: how much of its own time the entity has lived there. The entity's **origin** is the start of its first stage, or, where that start is not recorded, an instant the history gives ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). Personal time:

- is 0 at the origin;
- grows with world time inside a stage, by the length from one of its instants to a later one, except over a lived stretch of the stage;
- over a **lived stretch**, the presence of a participant entry with `lived` ([AKASHA-5](../AKASHA-5/SPEC.md)) that means the stage, grows by a length the span lasts ([AKASHA-3](../AKASHA-3/SPEC.md#spans)) instead of the presence's length, and inside it lies between its values at the presence's start and end and does not decrease;
- at the start of a later stage, is the greatest of its values at the stops the stage is started `from`, each in the stage that stop belongs to, grown by a length `lived` lasts where the start holds `lived`.

Two lived stretches of one stage do not overlap: one ends no later than the other starts, a time constraint. What a history gives personal time where these leave it free, the length lived and its course inside a lived stretch, is fixed by the history as the origin is.

An entity's knowing, believing and fluents are read in its **personal order** ([AKASHA-4](../AKASHA-4/SPEC.md), [AKASHA-2](../AKASHA-2/SPEC.md), [AKASHA-5](../AKASHA-5/SPEC.md)): of two of its points, each an instant read in a stage that holds it, the one with less personal time comes first, whatever their order in world time. A stage reads them over its past: each way, stop and change counts in the stage it belongs to, and the personal times of the stages of the past are compared. What counts in a stage that continues it changes nothing for it, whatever its personal time, so one who leaves does not know as she leaves what she comes to know as she arrives, though both have one personal time. A reference that means the entity out of world time at an instant reads there one of its stages and the personal time of that stage. Of the stages whose stop is not later than the instant, it is one that none of the others continues through any number of starts, and its personal time is its value at the stop where a `from` names the stop, and that grown by the length since the stop where none does. Where no stop is that early, it is the first stage, and its personal time is run back with world time from its start. Where more than one stage has ended so, as when both bodies of one who divided are dead, each history picks one, for a proposition or a question one at each instant whatever is read there ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). A reference whose `stage`, or whose event's one start or stop, gives a stage that does not hold the instant it is read at still means that stage. In a proposition the stage has no personal time there: an `age`, `lived`, `located`, fluent, `knows` or `believes` read through it is `false` there. In an event, but for an entry of `participants` and a `location` effect, whose stages hold them, it reads that stage as a reference that means the entity out of world time does, as if the entity had no other: after its stop, its personal time at the stop, grown by the length since where no `from` names the stop, and before its start, its personal time run back with world time from there. So an honour given to one who has died counts alike whether the record names her only stage or none, and one given to the girl who has left for the past goes with her there.

### Time in propositions

These give the time propositions of [AKASHA-2](../AKASHA-2/SPEC.md) their meaning in one history.

- **age**: every granule of the first unit has one length, *L*. In a world without a reference calendar no age is counted: an entity has ages at an instant where the reference means a stage that holds it, written `{"least": null, "most": null}`. An entity is *n* at an instant when the stage a reference to it means there has a personal time there at least *nL* and less than (*n* + 1)*L*. Where the reference means no stage, or the personal time is below 0, the entity has no age there, and an age proposition is `false`. Age is counted in the first unit of the reference calendar, whatever it is named, or of the calendar an age proposition names with `"calendar"`, whose first unit then gives *L*. Where that calendar has `age` ([AKASHA-3](../AKASHA-3/SPEC.md)) with `unit` *u* and `first` *f*, let *o* be the stage's **personal origin**, the instant at which its personal time would be 0 run back with world time from its start, a first stage's origin, and *w* the instant at which the personal time, run with world time from *o*, would reach its value at the instant asked: the entity is *f* + *n* there, *n* being the number that holds as above for the length from the start of the granule of *u* that holds *o* to the start of the granule of *u* that holds *w*. So an age counted by the years begun goes up with the years of the world one is in, and one who arrives in another part of a year than the one she left may be a year older or younger by it, however often she crosses never more.
- **lived**: `value` is a span, and the proposition holds when the personal time at `to` less the personal time at `from`, each in the stage a reference to the entity means at that point, is a length the span lasts ([AKASHA-3](../AKASHA-3/SPEC.md#spans)). Where the reference means no stage at either point, it is `false`.
- **elapsed**: `value` is a span, and it holds when the point `to` lies in the granule the span places after the one holding `from`, or in one of those a range places, as an offset places them.
- **precedes**: the end of `a` is not later than the start of `b`.
- **exists**: `true` at an instant when the reference to the entity means there a stage that holds it, the stage `stage` names where given; otherwise `false`.

A proposition whose `at` is an anchor is read at the anchor's point. One whose `at` is a time is, in a history, `true` when it is `true` at some instant the time allows, and `false` otherwise. "Nine years old in the spring of 2003" is true if she is nine on some day of that spring.

## Interactions

A time refusal names the records of a minimal conflicting set, as [AKASHA-1](../AKASHA-1/SPEC.md) gives, and the points each record places with the ranges, written as above, that the rest of the set allows them.

The truth of a proposition across the histories the records allow is [AKASHA-2](../AKASHA-2/SPEC.md). A statement there narrows the histories, so a statement of age, elapsed time or time lived is one more constraint on the points here. The `exists` effect and the `stage`, `from`, `to`, `lived` and `knows` fields of a participant entry are of the forms of [AKASHA-5](../AKASHA-5/SPEC.md). What each stage of an entity knows is [AKASHA-4](../AKASHA-4/SPEC.md), where it is [AKASHA-11](../AKASHA-11/SPEC.md), and how a calendar counts ages, its `age`, is [AKASHA-3](../AKASHA-3/SPEC.md). In a world with branches the points here are one clock for every branch, and stages, references and personal time are read in each branch as [AKASHA-9](../AKASHA-9/SPEC.md) gives.

## Alternatives considered

**Durations in a fixed unit, such as seconds.** Every phrase would have to be turned into a length, by whoever writes the records (forbidden: A5 of [the criteria](../review/CRITERIA.md)) or by a fixed rule that gets the calendar wrong. "A month after January 31" has no length that is right for every month.

**At most one of `duration` and `end`.** It left no way to say both how long an event lasted and where it ended: ten days that end before the war needed a statement beside the event. `duration` relates the two points and `end` places one of them, so they are two constraints like any others, and two that disagree are a contradiction the time phase names.

**A `before` form placing the end of an event with a length.** "Before the war, for ten days" is read as wholly before it, and the form could bound the end where the event has `duration`. A form would then place the start or the end by its direction and by the fields beside it, and one written as the `time` of an event would no longer mean what it means in an `end`, a `from` or a calendar's `start`. A form places one point wherever it is written, and `end` says where the end lies.

**Pinned dates with the relation kept as text.** The date would not follow when the event it was counted from moves. "The fifth night of the funeral" is lost this way.

**Parts only of the form's own calendar.** A people's lunar calendar may have days but no hours, and the court's calendar the hours and the night. "The night of the lunar 15th of the 8th month" could be recorded only through an event made to mark that day and an offset of 0 days from it, with the night as the court's part: a record the canon had no use for, made to carry a date to another calendar.

**The window of another calendar's part list taken in the granule of its unit that holds the start of the form's granule.** It fits the night it was written for, but the court's morning of a lunar day that begins at the court's 18:00 then lies wholly before the lunar day, and a part of a coarser unit, such as a season, may lie months from the date, so the date stops placing the point.

**The point kept in the form's granule and in a window of the part list taken in any granule of its unit that overlaps it.** It keeps the point in the date, but it cuts a night at the end of the day it starts in, where people count the whole night as that day's.

**Parts of another calendar copied into each calendar.** A lunar calendar with no hours has nowhere to put a night, and a calendar with hours of its own would say twice what the court's hours already say.

**A part only inside a dated granule.** Whether a day in the seventh month falls in a spring tide, the tide being a cycle beside the calendar, could then be asked only day by day, as a part of the tide cycle could be given only with a date of the cycle's own unit, and "the spring tide in July" could not be said. A path across the flats open only on spring-tide evenings could not be said either. A part on its own, held in an array with other forms that all hold, says both: `[{"at": {"month": 7}}, {"part": "spring_tide"}]`, and `[{"part": "spring_tide"}, {"part": "evening"}]`.

**`on <event>, unit` as its own form.** It meant the same as an offset of 0, and two spellings for one thing is one too many.

**`within`, an offset bound up to a span.** `{"after": <anchor>, "within": <span>}` held the instants after the anchor's point up to the end of the granule the span places after the one holding the anchor. That is the array of the form without `within` and an offset form whose range runs from 0 of the span's unit to the span: `[{"after": "ev_war"}, {"after": "ev_war", "offset": {"least": {"day": 0}, "most": {"day": 5}}}]` for five days. The offset form places the granules from the one holding the anchor to the one the span places, and the form without `offset` cuts them at the anchor's point, which the first of them holds, so both spellings place the same instants, the anchor's point a strict bound and the end of the span's granule not in them; `before` likewise. Where the span places the granule holding the anchor itself, as `{"day": 0}` does, the range's ends are equal and refuse, and the array holds the span as a plain offset. It was a second spelling of one thing.

**Personal time only between stages.** Personal time could differ from world time only across the gap between a stop and a later start. The author of the woodcutter in the cave would then have to choose between his being there and his not ageing: as a gap he is nowhere for sixty years, so the line that he just sat there is false; as one stage he ages sixty years. A lived stretch says it where the entity is present, with the same `lived` that says it across a gap.

**An even rate inside a lived stretch.** Personal time inside a lived event could run at a fixed fraction of world time, so that an event inside it had an exact age. No record says the rate, and a story need not have one. Bounding it by its values at the event's ends gives only what the records say, and a statement narrows it where a line says more.

**A stop at the last sighting for a vanishing.** It says the entity left the world at that moment, which the author has not said. A man who vanishes in the mist is then surely out of the world after it and nowhere on the mountain, and filling in his fate means moving the stop as well as adding to it.

**Ages counting on after death.** An age was once the time since the birth, alive or not, so the dead kept ageing. "She would have been 73" is the time elapsed since the birth, which `elapsed` says. An age is of an entity in the world, read in its personal time, and a stage that has stopped has none.

**A split as a new entity.** A copy recorded as an entity of its own starts with nothing of the one it came from: no knowing, no fluents, no age, and every question about the one who divided names two entities. Where the author means two beings, that is still the record. A split is one being in two bodies.

**Two places at once in one stage.** A stage at two places at an instant is no longer a worldline, and the `travel` check and `located` read one place for a stage at an instant ([AKASHA-11](../AKASHA-11/SPEC.md)). Two bodies are two stages.

**A merge's personal time given by the history**, anywhere between the least and the greatest of its stops'. What either side came to know before the merge is behind the one who came back together, and an entity's knowing is read in its personal order, so the merged stage starts no earlier in it than any stop it continues: the greatest is the least value that keeps that order. Below it, the one who came back would not yet know what the longer-lived side knew. That no more was lived than that is a default, which `lived` changes.

**An event id naming its start in every form.** "After the collision" was read as after the collision began, so an event the records put after it could fall while it was still going on, and the collision's effects were `open` at its start. Writers spelled out `{"event": <id>, "point": "end"}` to say after the event was over, and left it out where they meant the same. Writers mean after it was over, and the `after` of Allen's interval algebra means that. A record that means after the event began says so with `{"event": <id>, "point": "start"}`.

**`after` and `before` holding the anchor's instant.** A meeting written `before` a participant's birth, with neither given a length, was allowed as a meeting of length 0 at the birth's instant, where the participant already exists, so the records were accepted where the writer had made a mistake. With the anchor's instant a strict bound, such a meeting leaves no history, and the batch refuses. Touching at one instant, the `meets` of the interval algebra, is not written with `after` or `before`.

## Notes

**Note.** Without later stages and lived stretches, in the standard terms this is a simple temporal network (each constraint bounds the difference between two points) extended with granularities, as in temporal constraint networks with granularities. Over dense time some bounds are strict (after a start, before the next granule), so the network is solved over difference bounds that carry whether they are strict, as difference bound matrices do. Strictness changes no complexity. Where every constraint is such a bound, one way to decide whether a history exists, and the range of any point, is Floyd-Warshall over the network, with the granule start of each point added as its own point and its bounds rounded to calendar boundaries until they stop moving. Each pass of Floyd-Warshall is polynomial in the points, but no bound on the number of passes is proved, and deciding whether a network with granularities in general has a solution is NP-hard, so an implementation bounds the passes as it bounds its other work ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)). Each such constraint is min-closed and max-closed in the standard terms: from two histories, the earlier place of every point is a history again, and so is the later, where every calendar's start lies at a fixed instant (a granule start counted from a point that moves reads two points, and is neither). Where the rounding stops, the earliest places left to the points are then a history, or, where one of them is strict, histories come as near to them as one likes, and so with the latest: whether a history exists, and the range of each point from instant 0, are exact. The proof is in [`proof/PROOF.md`](proof/PROOF.md#10-the-earliest-places-of-the-points). The distance between two other points need not be: a point that lies only on the starts of a unit leaves gaps between them that the bounds hold as one stretch, so each end of a distance is checked by holding the two points to it and rounding again, and lowered until a history lies there. Where a calendar's start moves, the bounds the rounding leaves hold every history and need not hold one: whether they do is decided by branching, as an integer program is, since a point off the starts lies in every history at or before the last start before it or at or after the next one, and each end of a range is checked there as an end of a distance is. That the rounding stops is a reading of these rules, not a proof. Some records are disjunctions instead: a statement whose proposition holds in more than one region of the points (a `not` of a bound, a `located` of an entity with stays, which may hold at one of them or only before or after the others, [AKASHA-11](../AKASHA-11/SPEC.md), a fluent with more than one change, [AKASHA-5](../AKASHA-5/SPEC.md)), an occurrence of a recurrence, which may lie in any occurrence's window ([AKASHA-5](../AKASHA-5/SPEC.md)), a point at a partial date, which may lie in any granule it names, a point in a part form, which may lie in the window of any granule, and an offset or a part list counted from a point whose granule is not fixed, which leaves the point it places in several disjoint windows (the night of the day after an event that may lie on any of three days). With them deciding a history is a disjunctive temporal problem, which is not one simple temporal network: it grows exponentially with the disjunctions the other records leave undecided, and each choice of one side of every disjunction is one simple temporal network, solved as above. A refusal pays this once per record in the deletion filter.

**Note.** Instant 0 lies at 0 in every history, so a constraint between a point and instant 0, such as a date, bounds that point alone. The other points, with what else a history fixes ([AKASHA-2](../AKASHA-2/SPEC.md#truth)), then split into **components**: two of these are in one component where a chain of constraints joins them, each reading two of them, a disjunction reading what any of its sides reads. The set of histories is the product of the components' sets, as in the independent subproblems of a constraint satisfaction problem. So a history exists where every component has one, and a length between two points of one component is read in that component alone. The length from a point *a* to a point *b* of another component runs from the least *b* lies after instant 0 less the most *a* does, to the most *b* does less the least *a* does, and an end is strict where either bound it is made of is. The proof is in [`proof/PROOF.md`](proof/PROOF.md#6-the-histories-are-the-product-of-the-components). A proposition that reads points of several components ties them, and is read over the product of those components. So a search can take each component on its own: it grows exponentially with that component's undecided disjunctions alone, and a world of parts that share no point costs the sum of its parts, not their product.

**Note.** Personal time adds one point to the network for each stage, its **personal origin**: the instant at which its personal time would read 0 if run back with world time. An age at a point of a stage is the length from the stage's personal origin to the point, so an age statement is still a difference constraint. The link from a stage to the one it continues is not: for a stage started at *a* from a stop *d* of a stage *s*, origin(*a*) = start(*a*) - (end(*d*) - origin(*s*)) - lived, and a lived stretch links the personal origins before and after it the same way. Each bounds a sum of two differences, which is not one simple temporal network, and with them deciding a history is linear programming over the points, polynomial over the reals, and the disjunctions above make it a disjunctive linear problem. Where every history puts the start at one length from the stop, the link is a difference again; two points dated to the last unit are not so held. A solver that adds the link as a difference bounded by the current ranges of its points, solving again until they stop moving, is exact only there, and elsewhere may accept what these rules refuse.

**Note.** Where nothing says otherwise an entity has one stage, from its start to its stop, and its personal time is world time from its origin, inside the stage and outside it, so every world written before stages means what it meant but for ages after death. A time traveller is a stop in 2041 and a start in 2009 `from` it. Someone away from the world, as in a fairy hill whose one night is thirty years outside, is a stop, and a start `from` it thirty years later with `lived: {"day": 1}`. Someone present while little of their own time passes, as the woodcutter in the cave, is a participant entry with `lived` of the event they sit through. A saint raised from the dead is a start `from` the death. Which of these a story is, the author says.

**Note.** A stage with no recorded stop reaches on without end. So until the author records that a traveller has gone back, a later reference without `stage` may mean her as well as her younger self, and what rests on it is `open`. That is the archive not knowing yet, not a fault.

**Note.** A vanishing whose outcome the author has not decided is a stop placed only after the last sighting, `{"after": <the sighting>}`, with no `from`: every later instant is then `open` for the entity's existence and its age, and filling it in places the stop, or adds a start `from` it. A stage holds the presence of every participant entry that means it, so a later sighting pushes such a stop after itself with no record changed, as of a man who vanished in the mist.

**Note.** A body after death has no form of its own. A thing started at the death, recorded as its own entity, carries what the story says of it.

**Note.** In a world where no start holds `from` and no participant entry holds `lived`, every bound the records give a point or a length is a whole number of granules of the reference calendar's last unit, strict or not. So a range's ends, a length's bounds and the ends of the stretches of [AKASHA-6](../AKASHA-6/SPEC.md) fall on starts of the last unit's granules. Elsewhere personal time may tie points together, and a bound need not be whole: where a traveller leaves at *q* for *p*, is 0 at *p* before she leaves and 2 at *q* after she came, the length from *p* to *q* lies strictly between a half and one and a half, written with a `least` of 0 and a `most` of 2, both strict. In a world without a reference calendar the records give no granule, so every bound of a length is 0, strict or not, or `null`, and every end of a range or a stretch is `null`. The proofs are in [`proof/PROOF.md`](proof/PROOF.md#7-without-ties-of-personal-time-every-bound-is-whole).

**Note.** The windows of a recurrence without `until`, of a partial date and of a part form go on without end. Where the other records bound the point they place, finitely many windows lie inside the bound. Where they do not, the windows past every bound the other points give differ only by a shift of whole granules of the first unit, the period of a calendar, or of the calendars together, so a few of them stand for all. That this keeps every answer computable is a reading of these rules, not a proof.

**Note.** Two phrases have no form: "before the summer ends" (an anchor that is a part's end, not an event's), and "until Minjae comes, she tells no one" (a negation over a span of time). Each is a gap in what a record can say, not in what these rules mean.

**Note.** A being that dwells outside the world and appears in it, a god in its avatars, is out of world time between its stages and goes on knowing what it knew. Two avatars at once are a split, and their return a merge.
