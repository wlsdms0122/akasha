# AKASHA-3: Calendars

Status: draft

## Summary

Once a world says a date or a span, it defines its own calendar as a record: a chain of units from the biggest to the smallest, cycles such as weeks that run beside the chain, named parts such as seasons and times of day, and eras that count years from an event. Other calendars may lie beside it on the same world time. World time is a count of the smallest unit, and a calendar cuts it into granules: a date names one, a part names a stretch inside every granule of a unit, and a span counts granules the way people count "a month and three days". How a record places an event's start and end with these is [AKASHA-8](../AKASHA-8/SPEC.md).

## Motivation

The calendar is the world's. A fantasy world may have ten-day weeks and no months. A modern one has months of 28 to 31 days. So the units, their lengths and their names are data, and no rule here names a particular unit.

A modern-day memo of some thirty time expressions shows what a calendar without cycles, months of several lengths and parts of any unit loses: about one in three has to be widened or cannot be said at all. With the forms below, the seasons, "the Friday of the following week" and "the summer she turned thirteen" go in as said, and Akasha computes 2024-02-23 18:00 to 20:59, and summer 2007.

People also count by more than one calendar, and not from its first year alone. A colony keeps a year of its own beside the one it left, a court dates by the reign, and a date said so has to move with the event the count starts from. An age is counted by completed years in one place and by the years begun in another, so the same life gives two numbers, and which one a line means is a fact of the world's calendar. And "on the third to the fifth day" is as much as the author has said, so a span may be a range, where one number would claim more.

## Rules

### The calendar record

A world holds at most one record of type `calendar` without `base`, its **reference calendar**, and may hold other calendars beside it (below). A record **needs** the reference calendar where it holds a date, a span, a part list or an `age` proposition ([AKASHA-2](../AKASHA-2/SPEC.md)); a time whose forms are all `after` or `before` without `offset` holds none of these. A world that holds a record that needs it and no reference calendar refuses at the shape phase, with one reason for each such record, its `field` the pointer of the first value in it that needs the calendar in ascending code point order of pointers; a world that holds two reference calendars refuses there too.

| field | value |
|---|---|
| `type` | `"calendar"` |
| `id` | the record's id |
| `epoch` | optional string: what the first unit's numbers count from, for people. Akasha does not read it |
| `units` | a non-empty array of units, the biggest first |
| `cycles` | optional array of cycles |
| `parts` | optional array of parts |
| `eras` | optional array of eras |
| `age` | optional `{"unit": <name of a unit of the chain>, "first"?: <integer>}`: how ages counted on this calendar are taken ([AKASHA-8](../AKASHA-8/SPEC.md#time-in-propositions)). An age, as age reckoning counts it, is counted from the start of the granule of `unit` that holds the personal origin of the stage counted ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)), its birth for a first stage, to the start of the granule of `unit` that holds the instant counted to, and the age in the first granule is `first`, 0 when absent. A `unit` that names no unit of the chain refuses at the shape phase |
| `base` | other calendars only: `{"calendar": <id>, "unit": <name>, "count": <positive integer>}`: one granule of this calendar's last unit lasts `count` granules of that unit of that calendar, a unit of its chain whose granules all have one length |
| `start` | other calendars only: an anchor, a date, or a time ([AKASHA-8](../AKASHA-8/SPEC.md)): this calendar's first unit's granule numbered `first` begins at that point, at the start of the date's granule, or at the point the time places |

A **unit**:

| field | value |
|---|---|
| `name` | string |
| `per` | how many of this unit one granule of the unit before it holds: a positive integer, or an array of positive integers. Absent on the first unit, required on every other |
| `first` | integer, default 1: the number of the first of this unit inside its parent |

`per` is an array only when the unit before it is not the first unit and has an integer `per`. The array then has that many entries, and entry *i* (from 0) is how many of this unit the granule of the parent numbered `first` + *i* holds. Days per month is `[31, 28, 31, ...]`, read by the month.

A **cycle** is a unit that repeats without regard to the chain, such as a week:

| field | value |
|---|---|
| `name` | string |
| `unit` | the name of a unit of the chain |
| `per` | positive integer: how many of `unit` one granule of the cycle holds |
| `start` | a date (below) of the calendar that holds the cycle, given to `unit` and written without `calendar`, as it can be of no other: the first granule of `unit` of one granule of the cycle |

A **part** is a named stretch inside every granule of a unit or cycle, such as a season of a year or a time of day:

| field | value |
|---|---|
| `name` | string |
| `of` | the name of a unit or a cycle |
| `from`, `to` | integers in the numbering of the **sub-unit** of `of` |

The sub-unit of a chain unit is the unit after it, and of a cycle its `unit`. A chain's last unit has no sub-unit and no parts. The sub-unit's numbers inside one granule of a chain unit run from its `first`. Inside one granule of a cycle they run from 1. `from` and `to` each lie from the first of these numbers to the last number of the granule of `of` that holds the fewest sub-granules; a part with any other refuses at the shape phase.

An **era** counts the first unit from an event rather than from the calendar's own start, as a reign or a new age does:

| field | value |
|---|---|
| `name` | string |
| `start` | a time ([AKASHA-8](../AKASHA-8/SPEC.md)): it places the era's start, and the era's first granule of the first unit is the one holding that point |

Every unit, cycle, part and era has a different name, and no unit or cycle is named `era` or `calendar`, the keys a date holds besides units, or `least` or `most`, the keys of a range of spans (Spans). A calendar that breaks either refuses at the shape phase.

### Other calendars

A world's people may count time in more than one way: a colony whose day is thirty standard hours, a people with a lunar year beside the court's solar one. Each such way is a calendar of its own, with `base` and `start`. Its granules lie on the same world time as the reference calendar's, from the point `start` places, each of its last unit as long as `base` gives. A calendar's or an era's start is a point of the history ([AKASHA-8](../AKASHA-8/SPEC.md)), as an event's start is, placed by its `start` as an event's `time` places the event's start; a date as `start` places it at the start of the date's granule. When `start` is a time relative to an event, the calendar moves with that event, as an era does.

But for the `start` of a cycle, a date or a span of another calendar holds `"calendar": <id>`; one without it is of the reference calendar, and one whose `calendar` names the reference calendar is not of its form. Names of units, cycles, parts and eras need differ only within one calendar. An offset and an `elapsed` are placed in the calendar their span is of, and a part list is of the calendar of the date or span it goes with, or of the reference calendar where it goes with neither (a part form, [AKASHA-8](../AKASHA-8/SPEC.md#time-forms)), unless it names another (below). `base` that forms a cycle between calendars refuses at the shape phase. Akasha writes dates on the reference calendar.

### Instants and granules

World time is the real numbers, and an **instant** is one of them. A granule is a half-open stretch of instants, from its start up to but not including the start of the next. The first unit's granule numbered `first` begins at instant 0. Its granules follow each other without end in both directions, numbered by the integers.

Each granule of a unit holds its children, the granules of the next unit, in order, as many as `per` gives. A granule of the last unit is 1 long, and every other granule is as long as its children together. Because time is dense, two points inside one granule of the last unit may still be ordered: on a calendar that counts only days, an event may begin after another that began the same day. A granule of a cycle is `per` granules of its unit long, and one begins at the start of the granule `start` names. The others follow and precede it without gap.

A **date** is a JSON object whose keys are `calendar`, optionally (Other calendars), `era`, optionally (below), and the names of the chain's first units, in order without a gap, each holding a number in that unit's numbering inside its parent. It names the granule of its last unit, the date's **unit**. A number outside its parent's count (February 30) refuses at the shape phase. In a date that holds `"era": <name>`, the first unit's number *n* then names the granule *n* − 1 after the era's first, and the keys after it count inside that granule as usual. Such a date is a place relative to the era's start, so it follows when the event the era starts from moves. Akasha writes dates without an era.

A **partial date**, ISO 8601's truncated representation, leaves out the first units: its keys are `calendar`, optionally, and the names of units of the chain in order without a gap, the first unit not among them, and it holds no `era`. It names every granule of its unit whose numbers of the units it gives are those, so `{"month": 7}` is the seventh month of every year. A number outside every count that the parents the date names can have, such as the 30th of a second month of 28 days, refuses at the shape phase; one that only some of them hold, such as a 30th day where months hold 29 or 30, names the granules in those. A partial date stands only in the `at` of a time form ([AKASHA-8](../AKASHA-8/SPEC.md)), and not there in the `start` of a calendar or an era or the `first` of a recurrence ([AKASHA-5](../AKASHA-5/SPEC.md)), the points a calendar's dates, an era's dates and a recurrence's occurrences are counted from; a partial date anywhere else is not of its form. The same holds for a part form ([AKASHA-8](../AKASHA-8/SPEC.md)), which names a window in every granule of its unit as a partial date names many granules.

The **window** of a part in a granule *g* of its `of` runs from the start of *g*'s sub-granule numbered `from` to the end of its sub-granule numbered `to`. When `to` is less than `from`, the `to` is counted in the granule after *g*, so a night from 21 to 3 belongs to the day it starts in and ends at 03:59 of the next.

A **part list** is a part or an array of parts, of one calendar. In an array each part after the first is a part of the sub-unit of the one before it, and every part but the last has `from` equal to `to`, so its window is one granule of its sub-unit and the next part applies inside it. The list's unit is the first part's `of`. A part list of another calendar than the one it would be of without `calendar` (Other calendars) is written `{"calendar": <id>, "part": <part name or array of part names>}`, and one whose `calendar` names that one is not of its form.

### Spans

A **span** is a JSON object whose keys are `calendar`, optionally, and at least one name of a unit or a cycle of its calendar, each holding a non-negative integer. A span may hold one cycle, and with it only the cycle's `unit` and the chain units after that; a span that holds two cycles, or a cycle and a chain unit before its `unit`, refuses at the shape phase. Its **unit** is its finest key, a cycle being coarser than its `unit`. A span is a nominal duration in ISO 8601's sense: a count of calendar units, not a fixed length.

A span **places**, after a granule *g* of its unit, a granule of its unit, key by key from its coarsest. For a key *u* holding *n*, take the granule of *u* that is *n* granules after the one holding *g*, and in it the granule of the span's unit with *g*'s **numbers within its parents**: the numbers, each inside its parent, of the granules of the units after *u*, down to the span's unit, that hold *g*. Where such a number is past the last one its parent holds there, it is that last one, so "a month and three days after January 31" places its three days after the last day of February. In a span that holds a cycle, the cycle is its coarsest key and is placed first, the units after it are its `unit` and the chain units after that, and the number of its `unit` among those numbers is the one inside the cycle's granule, from 1. That granule is *g* for the next key, and the one left after the finest key is the granule placed. A span places before *g* the same way, with each granule *n* before. Coarsest first is the order in which people count "a month and three days": the month, then the days.

So where every granule of each key, and of a cycle's `unit`, holds the same number of granules of the span's unit, the span places the granule *n* granules after or before *g*, whatever *g*'s position, *n* being the sum over its keys of the number the key holds times that number.

A span **lasts** at least the sum over its keys of the number times the shortest granule of that key, and less than the sum times the longest granule plus the longest granule of the span's unit.

Where a record writes a span, it may write a **range** instead, `{"least": <span>, "most": <span>}`: any span from `least` to `most`. Its two spans are of one calendar and have one unit, the range's unit, and the range is **ordered**: from every granule of that unit, the granule `least` places after it is not after the one `most` places after it, and the granule `least` places before it is not before the one `most` places before it, and from some granule the two spans place different granules. A range that breaks this refuses at the shape phase: where `least` places past `most` the range is not one stretch, and where the two place the same granule from every granule, as two equal spans do, the range is the span itself.

A range places, after or before a granule, every granule from the one `least` places to the one `most` places, both included. It lasts at least what `least` lasts at least, and less than what `most` lasts less than. So a split "ten to a hundred million years" before a founding is `{"least": {"year": 10000000}, "most": {"year": 100000000}}`, which no unit says: `{"year": 10000000}` lasts less than ten million and one years.

## Interactions

Times place points with the dates, spans and part lists given here, and a history gives every point and every calendar's and era's start an instant: [AKASHA-8](../AKASHA-8/SPEC.md). A date, a span or a part list is checked against its calendar at the shape phase of [AKASHA-1](../AKASHA-1/SPEC.md).

## Alternatives considered

**Weekdays and seasons as fields of a date.** A week does not divide a month or a year, so a weekday is not a digit of a date. A cycle beside the chain, with one granule whose start is given, makes the week a unit like any other and lets a part name its days. A season is a stretch of months, which a part of the year already says.

**A calendar in every world that holds a time.** An author who knew only the order of events had to invent a calendar the world does not have, and the canon then held what the author never decided. Records that hold anchors alone bound a length by nothing but 0 and give no date in any calendar, so they need none.

**One calendar per world, with other ways of counting as cycles.** A colony's thirty-hour day and four-hundred-day year can be laid as cycles over the standard hours. The lengths came out right, but cycles are not numbered, so "the colony's year 50" had no form, and the colony's calendar could not start from the landing it counts from.

**Eras as a fixed offset of the first unit.** A world's eras often start from an event whose date the author may still move, such as the year after an empire fell. A fixed offset would leave every date of the era behind when that event moved, and writing those dates as offsets from the event, which works, leaves the author's own way of dating unsaid.

**A span of units whose granules differ in length refused, or turned into its finest unit.** "A month and three days after the siege ended" then has to be written as days or as a date, which is computing, and as days it is wrong for every month but one length. Placing each unit in turn from the anchor's position says it as people count it.

**A span that mixes a cycle with no other key, or with any.** With no other key, "a week and two days after the siege" has to be written `{"day": 9}`, which is adding it up. With any, a week and a month have no order between them, since neither holds the other, so "a month and a week" has no coarsest key to place first. A cycle holds its `unit` and the units under it, so with those it is placed first, as people count it.

**A range ordered key by key**, each number of `least` no more than the same key's of `most`. Placing coarsest first, that is enough for `least` to be shorter, but a writer who means "forty days to two months after" writes `{"least": {"day": 40}, "most": {"month": 2, "day": 0}}`, whose day keys go the other way, and it would refuse. Ordered from every granule is what makes the range one stretch, and it is decided exactly (Notes).

**`least` before `most` from every granule.** A range of `{"day": 28}` to `{"month": 1, "day": 0}` on a calendar of civil months would refuse, since after January 31 and after every day of February both place one day, though after every other day they place two different ones. Where its two spans meet, the range places that one granule, a span from `least` to `most` like any other it places; only a range whose spans meet from every granule says nothing a span does not.

**A range whose two spans have different units**, such as `{"least": {"day": 40}, "most": {"month": 2}}`. An offset form's part list and `ordinal` are read in the form's unit ([AKASHA-8](../AKASHA-8/SPEC.md)), which such a range does not have, and a day and a month have no order where the month holds the day. `{"month": 2, "day": 0}` says the far end in the unit of the near one.

**A month or a day without its year as a recurrence.** "It was the seventh month" could be said as an occurrence of a yearly recurrence whose first lies in some seventh month. The recurrence would be a record the canon has no use for, it would need a first occurrence nobody said, and every month of the year would need one.

## Notes

**Note.** Placing a span coarsest key first, and taking the last day where the day is past the month's end, is how W3C XML Schema adds a duration to a date and time (Part 2, Appendix E) and how java.time adds a `Period`. The granule placed need not be a fixed number of granules after the anchor's: it may depend on where that granule lies in its parents, so where the anchor's granule is not fixed the offset is one of the disjunctions the Notes of [AKASHA-8](../AKASHA-8/SPEC.md) give: a window for each position the anchor may have.

**Note.** The calendar has one length per granule of the first unit, so leap years cannot be said yet. A world that needs them needs `per` that varies with the first unit's number, which this spec does not give. A lunar calendar's leap month needs the same.

**Note.** People count ages in more than one way. A mother says she is 73 on her birthday, with the hour of her birth unknown, and a story of Joseon counts ages as 세는나이 does, one at birth and one more each new year, so that a man of 28 completed years is 29. Both are a granule both ends are taken to and the age the first granule counts as: `{"unit": "day"}` and `{"unit": "year", "first": 1}`. Without `age`, an age is the completed lengths of the first unit since the birth instant.

**Note.** Whether a range is ordered is decided on finitely many granules. Take the coarsest unit such that every unit after it, down to the range's unit, has a `per` that is an integer; a range whose unit is a cycle holds that key alone and is ordered where its two numbers are. One granule of the range's unit for each granule of that unit inside one granule of the first unit decides it, after and before. The proof is in [`proof/PROOF.md`](proof/PROOF.md#8-whether-a-range-is-ordered-is-decided-on-finitely-many-granules).
