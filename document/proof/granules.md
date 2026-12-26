# Granules, spans and windows

A time form says where a point lies by the granules of a calendar. The solver reads each form into atoms over the point and over nodes for the granule starts it leans on. This page proves that these atoms leave the point exactly the instants the form allows, on both sides: where the form holds, and where it does not. What the solver then does with the atoms is [the search](search.md).

## Notation

- `t(i)` are the starts of the granules of one unit, in order, *i* an integer. A granule runs from its start up to but not including the next.
- An **aligned** node lies on a start of a `Granularity`: the starts of one `GridUnit`, those a `GranuleFilter` or a `GranuleRuns` admits where one is given. They are counted from the node of the calendar's start.
- A cycle `C` of *per* granules of its unit, one of which begins at granule *s*, starts at the `t(s + k per)`. `C + j` is the cycle moved on by *j* granules of its unit, with the starts `t(s + j + k per)`.
- A **definition** is a set of atoms on new nodes that gives them exactly one value in every history. Held in every history, it rules none out.
- `r` is the unit of a span and a **key** is a unit it names with a number.

What calendars, spans and parts are is given by [the spec on calendars](../../spec/AKASHA-3/SPEC.md), and its [proofs](../../spec/AKASHA-3/proof/PROOF.md) are used here by link. The forms are those of [the spec on points](../../spec/AKASHA-8/SPEC.md#time-forms).

## 1. The granule that holds a point is a definition

**Claim.** For a point *p* and a granularity with an admitted start, the atoms of a `HeldGranule` that holds *p* give its two nodes one value each: the last admitted start at or before *p*, and the next admitted start after that. So do the atoms for the granule after or before one that is held.

**Proof.** Admitted starts go on without end in both directions, and finitely many lie in a bounded stretch. So there is a last one at or before *p*. The atoms ask that the first node is an admitted start and not after *p*, that the second is the next admitted start after the first, and that *p* is before the second. Only that start and the next one meet them. An instant that is itself a start is held by the granule it begins. The bounds on how far apart the two nodes lie are the shortest and the longest distance between neighbours, so they rule out nothing.

Where a partial date's number is held by some parents only, the filter admits a parent by how many children it holds. That follows from its number inside its own parent, and as many granules in a row as its parent holds show every number. So a next admitted start is found within that many. ∎

## 2. The granule a span places

**Claim.** `SpanPlacement` places from a granule the one the rule on [spans](../../spec/AKASHA-3/SPEC.md#spans) places, after and before, with and without `ordinal`.

**Proof.** The keys are taken from the coarsest. A key moves the granule of its unit by its number, counted in order across parents. Each finer number is kept, or becomes the last its new parent holds where it is past it. That is the rule, key by key. A key of a cycle holding *n* is read as `n per` granules of its unit, which places the same granule ([proof](../../spec/AKASHA-3/proof/PROOF.md#5-a-cycles-key-places-as-a-key-of-the-cycles-unit-does)). Where the cycle is the span's only key, `ordinal` takes one from the number of cycles, and otherwise one from the finest number, as the rule on [time forms](../../spec/AKASHA-8/SPEC.md#time-forms) says. ∎

**The distance beside it.** The atoms also bound how far the placed granule lies from the first. Each bound holds in every history. A key of the span's own unit moves by as many granules as its number, each between the shortest and the longest. A key whose granules are all alike, with every unit after it down to `r` counted by an integer, moves by exactly its number times its length. Any other key moves from one granule of its unit into the one *n* on, so by more than *n* - 1 and less than *n* + 1 of them. ∎

## 3. How long a span lasts

**Claim.** The bounds the solver gives a length a span lasts are those of [the spec](../../spec/AKASHA-3/SPEC.md#spans), the least not strict and the most strict. For a range they are the least of its `least` and the most of its `most`.

**Proof.** The least is the sum over the keys of the number times the shortest granule of the key, and the most the sum of the number times the longest, with one longest granule of the span's unit added, which is not reached. This is the text of the rule. The shortest and the longest granule of a cycle over granules of different lengths are taken over the granules the cycle has, as shown in [the proof on cycles](../../spec/AKASHA-3/proof/PROOF.md#2-a-cycles-granules-have-finitely-many-lengths-which-come-round), and not as *per* times those of its unit. A span of 0 lasts at least 0 and less than one longest granule of its unit. ∎

## 4. A step never moves back

A bound can be carried through a map only where the map never moves back as its argument moves on. A span may move back: from the 30th of January at 20:00 a month places the 28th of February at 20:00, and from the 31st at 10:00 the 28th at 10:00.

**Claim.** Every step a network holds never moves back. Where the placement of a span may, the solver holds a disjunction of steps on sets of starts that are apart and are together all starts, each of which never does.

**Proof.** The step to the next start does not move back. Let the step be a placement by a span, with `u` its first key whose number is not 0. Let `w` be the deepest unit after `u` and before `r` that is counted by an array, where there is one.

*No such unit.* Take one key. It moves the granules of its unit all by one number, so their order stays. Of two granules of `r` in one granule of the key's unit, the numbers between are kept, as each of these units is counted by an integer and none is past a last. The number of `r` itself may be cut to a last, which moves neither past the other. So no key turns two granules round, and neither do all keys together.

*With such a unit.* `GranuleRuns` puts two granules of `w` in one class where, key by key and number by number down to `w`, each number is past the last of its new parent by the same amount, 0 where it is not past it. Let *g* come before *h* in one class, and take one key.

- If the two lie in different granules of the key's unit, the order of these stays, and so does that of *g* and *h*.
- If they lie in the same, take the first number after the key in which they differ, *x* in *g* and *y* in *h*, `x < y`. Both have the same new parent there, with one last number *l*. If *y* is at most *l* both are kept. If *y* is past *l*, then *x* is past it by less, or not at all, so the two would be of different classes. So *g* stays before *h*.

So each key down to `w` keeps the order of two granules of `w` of one class. Two granules of `r` in different granules of `w` of one class stay in order with them. In one granule of `w` they stay in order by the first case, as the units after `w` and before `r` are counted by integers. Keys after `w` keep the order by the first case as well.

Each granule of `w` is in one class, so the sets of starts in the classes are apart and are together all. `TimeFormula` holds a step in pieces as the disjunction of its pieces, so exactly one piece can hold in a placement, and it is the span's. ∎

Where the classes are not listed within `granule_steps`, the step is an `unknown` atom and the limit is named. The bounds of claim 2 stay.

## 5. The window of a part list

**Claim.** `PartWindow` gives the window of a part list in a granule of its unit as [the spec](../../spec/AKASHA-3/SPEC.md#instants-and-granules) does, also where the unit is a cycle over granules of different lengths, and where the window runs into the next granule.

**Proof.** *A part of a cycle whose unit's granules differ.* Let the part run from *a* to *b*, numbers from 1 to *per*. Its window in the *k*-th granule of `C` runs from `t(s + k per + a - 1)` to `t(s + k per + b)`, or to *per* further on where `b < a`.

- *The start* is the one start of `C + (a - 1)` that lies in that granule of `C`, as `0 <= a - 1 < per` and the `t(i)` rise.
- *The end* is the first start of `C + b` after the window's start. For `b >= a` the least *m* with `b + m per > a - 1 + k per` is *k*, and for `b < a` it is `k + 1`. It is no later than the next start of `C + (a - 1)`, as `b + m per <= a - 1 + (k + 1) per` in both cases.

So the atoms place both by an alignment and the two bounds beside it, and each has one value. If the part has more parts after it, then *a* is *b*, and they lie inside the one granule from `t(i)` to `t(i + 1)`. The first start of `C + b` after `t(i)` is `t(i + 1)`.

*Every other part.* The sub-granules of a granule of a chain unit before a given number are as long in every granule of that unit: where the sub-unit is counted by an array, its own granules are alike, and where its granules differ in length, it is counted by an integer, in the same order in each parent ([proof](../../spec/AKASHA-3/proof/PROOF.md#1-a-granules-number-inside-its-parent-gives-what-it-holds-and-the-calendar-repeats-with-its-first-unit)). So the window lies at fixed distances from the start of the granule. Where the last part has `to` before `from`, its end is counted from the end of the granule it is taken in. That end lies at a fixed distance from the start where the granule's length is known, as it is for a unit whose granules are alike, for a granule a part before it named, and for that of a full date. Otherwise it is the next start, which has a node. ∎

**A part list of another calendar.** Its window is the first that starts at or after the start `g` of the form's granule. The solver holds one granule of the list's unit whose window starts before `g`, and asks that the window of the next one does not. Windows of a part list start in the order of their granules, so exactly one granule meets this, and the next one's window is the one the rule names. ∎

## 6. A form that names many windows

A partial date, a part form, and a range with a part list each name one window in every admitted granule of a unit, or in every one from a first to a last. `WindowUnion` holds such a form.

**Claim.** The atoms for a point inside hold in exactly the histories in which some window of the union holds it, and those for a point outside in exactly the others.

**Proof.** *Which windows can hold a point.* The solver takes the admitted granule that holds *p* and a number of admitted granules before it. A window starts no earlier than its granule, so none after these can hold *p*. It is to be shown that none before them can.

- *A part list of the form's own calendar.* The window in a granule ends no later than the window in the next one starts ([proof](../../spec/AKASHA-3/proof/PROOF.md#4-a-parts-window-is-one-stretch-and-the-windows-of-a-part-follow-one-another)), so before the next granule ends. So only the granule that holds *p* and the one before it can matter. The one before is left out where every window ends in its own granule: where its end is at most the shortest granule after its start, or is the first start of the closing cycle with nothing added.
- *Any other window*, that of a partial date or of a list of another calendar. Let every window end at most *R* after the start of its granule, and let no granule be shorter than *m*. The window of the *k*-th admitted granule before the one that holds *p* can hold *p* only where `k m < R`. A parent that holds a partial date's granule is at least as long as what lies before that granule and the granule itself. So where the window passes the end of the date's granule by at most *x*, the *k*-th before can hold *p* only where `(k - 1) m < x`. The solver takes as many granules as the smaller of the two leaves. For a list of another calendar, the granule its window is taken in starts less than the longest such granule, less the window's own start in it, after the start it is counted from. That gives *R*.

*Inside.* Where one window alone can hold *p*, the point is held to it. Otherwise a new node is aligned to any admitted start, and *p* lies in the window there. Some value of the node meets this exactly where some window holds *p*.

*Outside.* The point misses each of the windows that can hold it: it lies before its first instant, at or after its end, or the granule is not one the range admits. By the first part that is to lie in none.

*A range* admits a granule whose start lies from the first to the last, both included. For a part of a cycle over granules of different lengths, there is one start of `C + (a - 1)` in each granule of `C`, by claim 5. So the windows from the first granule of `C` to the last are those from the start in the first to the start in the last. ∎

## 7. Each form allows what the spec says

**Claim.** `TimeFormReader` gives each form of [the table of time forms](../../spec/AKASHA-8/SPEC.md#time-forms) a `PointWindow` whose inside holds in exactly the histories in which the form places the point, and whose outside holds in exactly the others.

**Proof.** A `PointWindow` has definitions, which hold on both sides, and edges. The start of a window is in it and its end is not. The point lies outside a stretch exactly where it lies before the start, or at or after the end.

- `at` *with a full date.* The date's granule starts a fixed distance after the calendar's start. With an era it is counted from the start of the granule of the first unit that holds the era's start, a definition by claim 1, whose granule is number 1.
- `at` *with a partial date.* One granule is named in each granule of the unit above the date's first, where that holds the number, and its place follows from the numbers. This is a union, by claim 6. A number that only some parents hold is a filter on the parents, by claim 1.
- `after` *or* `before` *with* `offset`. The granule that holds the anchor's point is a definition, and so is the one placed, by claims 1, 2 and 4. An offset of 0 gives the granule of the anchor. For a range, the whole granules from the first placed to the last are one stretch. `before` turns the two round, as `most` then places the earlier. A part list gives claim 5, or claim 6 for a range.
- `after` *or* `before` *without* `offset`. One strict edge at the anchor's point: an `after` form is not met at that instant, and its outside holds the instant.
- `part`. This is a union over every granule of the list's unit, by claim 6.

An array of forms holds where each does, and fails where one does. ∎

## 8. The windows two unions share

**Claim.** Where `TimeFormReader` gives the instants two unions of windows share, it gives them all and no others.

**Proof.** *Ranges.* The windows of a union are in order and do not overlap. So a union with a range is the union without it, held between the first instant of its first window and the end of its last.

*Without ranges.* The unions are read only where every calendar they use starts a fixed distance after one calendar's start, by `CalendarFrame`. Then every window lies at fixed instants after that start, and each union repeats after a common length *P*, by `Periodicity`. `PeriodicUnion` lists the windows that hold an instant from 0 up to *P*, those that reach in from before among them. What the lists share from 0 up to *P*, repeated every *P*, is what the unions share. Each stretch of it is one window in every granule of a cycle *P* long. A stretch cut at *P* goes on as the first stretch of the next granule, so no instant is lost there. ∎

Where the calendars start at points that move against each other, or the windows of one period are more than `period_windows`, nothing is given and the limit is named.

## What it rests on

| assumption | kept by |
|---|---|
| A granule's place, number and length by its position | `CalendarGrid`, `CalendarGridTests` |
| The next and the last start at or past an instant, filters and runs among them | `Granularity`, `GranularityTests`, `GranuleRunsTests` |
| The classes of claim 4 are listed whole, though they are walked in stretches and not granule by granule | `SpanPlacement`, `SpanPlacementTests` |
| Numbers of dates and parts lie in their parents, `ordinal` has a finest number of at least 1, and a part list of another calendar has a unit no longer than the form's | `CalendarConformance` |
| A calendar that starts at a date starts exactly there, and its tick is the length of its last unit in granules of the reference calendar's last unit | `TimePhase` |
| Definitions stand outside every choice, or hold wherever they are read | `PointWindow`, `WindowMember` |

## Not proven

- That `SpanOrder` decides whether a range is ordered. What the spec asks is decided on finitely many granules, by [the proof beside it](../../spec/AKASHA-3/proof/PROOF.md#8-whether-a-range-is-ordered-is-decided-on-finitely-many-granules). `PlacementCells` reads fewer than those, the corners of cells on which both spans move a granule by a length that grows evenly. That these corners are enough is not shown here.
- The windows of a recurrence, `RecurrenceGranules`.
- That the bounds a rounding leaves on the nodes of these definitions are the narrowest. That is [the search](search.md#9-where-a-range-and-a-length-are-exact), and it does not hold for every world.
