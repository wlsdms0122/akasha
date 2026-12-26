# Personal order

An entity's ages, and what it knows, believes and is, are read in its own time and not in world time. The solver writes personal time as the distance from an origin, one origin for each part of a stage, so that two instants of one entity compare by a difference or a link. This page proves that these constraints leave exactly the personal times the rules allow, but for one kind of jump, and that ages, starts and stops, unrecorded instants and the order of tellings are read from them as the rules say. Which stage a reference means is [stage picks](stage-picks.md). What the solver does with the constraints is [the search](search.md).

## Notation

- A **reading** is a stage as read in one branch (`StageFrame`). In a world without branches it is the stage. `P(s, t)` is the personal time of the reading *s* at the instant *t*.
- An **origin** of a part of a reading is a node *o* with `P(s, t) = t - o` for each instant *t* of the part. It is where personal time would be 0 if it ran with world time all the way back, and it need not be an instant of the stage.
- A **point** (`PersonalPoint`) is a node, the origin it is read from, and a condition on the history under which it is read so. Two points compare by their distances from their origins: by a difference where the origin is one, and else by a `DifferenceLink`.
- A **lived stretch** (`LivedStretch`) is the presence of an entry with `lived`. It is **held** by the reading of the stage its entry means. A **change** is a start or a stop of a fluent, of knowing or of believing.
- The **line** of a reading is its predecessors, itself, and the readings of its branch that have it among theirs, as [the spec on branches](../../spec/AKASHA-9/SPEC.md#personal-time-across-branches) gives. The **past** of a reading is its predecessors and itself.

Personal time is given by [the spec on points](../../spec/AKASHA-8/SPEC.md#personal-time). That it has one value at each instant and never decreases is [proven beside it](../../spec/AKASHA-8/proof/PROOF.md#1-a-stage-has-one-personal-time-at-each-instant-and-it-never-decreases).

## 1. The origins of a reading are its personal times

**Claim.** Take the instants outside the inside of every lived stretch. The placements of the origins that `StageMap` makes and `StageTimeReader` binds give at these instants exactly the personal times a history may give.

**Proof.** *A first stage.* With a recorded start its origin is the node of the start, where personal time is 0. Without one the origin is a node that nothing binds, as the history gives it.

*A later stage.* Let its start be `from` the stops *d*, with the personal times `P(d)`, and let `lived` last at least *l* and less than *m*. The rule asks that `P(start)` is the greatest `P(d)` grown by such a length. The solver asks that `P(start)` is at least `P(d) + l` for each *d*, and less than `P(d) + m` for some *d*. The first is so exactly where it is so of the greatest. The second is so exactly where it is so of the greatest too, as what is less than some `P(d) + m` is less than the greatest one. Without `lived` both bounds are 0 and reached. Each stop is read in the branch the rule gives: that of the start where the stop's event holds there, and else the one branch it holds in.

*A lived stretch.* Each stretch a reading may hold has an origin before it and one after it (`LivedStretchOrigins`). Where the reading holds it, a link asks that personal time grows from its start to its end by a length the span lasts. Where the stretch lasts no world time the two origins are equal, so that one instant has one value. Two stretches held do not overlap, so they have an order. Of two that both lie at one instant, the one first in a fixed list counts as earlier, and neither changes the value there. The origin before a stretch is that after the last held stretch before it, or the reading's own where there is none. So by going from stretch to stretch each origin is the one the rule gives.

*Which origin an instant reads.* An instant of the reading lies at or before the start of every stretch held, or inside one, or at or after the end of one and at or before the start of each later one. These are the conditions of its points. Where an instant meets two of them, it is the start or the end of a stretch, or lies at one of no length, and both origins give one value. A stop reads the origin after the last stretch held, as a stage holds no stretch past its stop. ∎

In each branch the nodes are its own, but for the points of events. A stage that runs on in two branches may so live another length over one stretch in each, as [a history fixes in each branch](../../spec/AKASHA-9/SPEC.md#histories) what the records leave open.

## 2. The course inside a lived stretch

Inside a stretch the rule asks only that personal time lies between its values at the two ends and does not decrease. `LivedStretchInterior` keeps what is read of this course: a point, with the value at one instant, and a **split** (`CourseEntry`), which says that the course is at most a value *x* before an instant *u*, and at least a value *y* from an instant *v* on, `u <= v`.

**Claim.** Let finitely many points and splits be read inside a stretch. The constraints between them hold exactly where a course that the rule allows, and that is continuous from the right, has them all.

**Proof.** Each entry bounds the course from below from its instant on. Each bounds it from above up to its instant, a split without that instant itself. For each two entries the constraints ask: where some instant lies under the lower bound of the one and the upper bound of the other, the lower is at most the upper. Every course that has the entries meets this, as it does not decrease.

*The other way.* Let `f(t)` be the greatest of the value at the stretch's start and the lower bounds of the entries whose instant is at or before *t*. It does not decrease, and it is continuous from the right, as it steps up at an instant and holds the new value there. It is at least each lower bound by its making. Where an upper bound holds at *t*, each lower bound that `f(t)` is taken over meets it, so `f(t)` is no greater. Every entry lies between the values at the ends of the stretch, and so does *f*. At a point the two bounds are one value, so *f* has it. ∎

Of points alone nothing is lost: their values, in order, are those of some course exactly where they are those of one that is continuous from the right.

## 3. A window over a lived stretch

A proposition that fails at every instant of a window asks of each stage that no instant of the window has a personal time in a set of the form *a* up to but not including *b* (`PersonalStretch`): an age, or a fluent from a start to what ends it.

**Claim.** `StageMap` reads this of a stage with lived stretches such that the constraints hold exactly where it is so for some course that is continuous from the right and has the values the other entries read.

**Proof.** *Outside every stretch* personal time runs with world time from one origin in each segment, so the window, held to the segment, is compared with *a* and *b* there. The ends of a stretch belong to the segments beside it.

*Inside a held stretch, from the constraints.* A split is asked for, where no instant of the window lies from *u* up to *v*. Before *u* either no instant of the window lies, or *x* is less than *a*. From *v* on either none lies, or *y* is at least *b*. So no instant of the window has a value in the set.

*To the constraints.* Take a course that is so. The instants of the window inside the stretch are **low**, with a value below *a*, or **high**, with one of at least *b*, and each low one lies before each high one. Let *v* be the greatest lower end of the high ones. The course is continuous from the right, so its value at *v* is at least *b*, or *v* is the start of the stretch, whose own value no split reads. Let *w* be the least upper end of the low ones.

- *w is a low instant.* The value stays below *a* for a while after *w*, so *u* may be put after *w*, before *v* and with values below *a* up to it.
- *w is not one.* Put *u* at *w*. The values before *w* are below *a* but may come as near to *a* as one likes. Cut the course before *w* off at a number below *a* that is above every end of a set, every value read before *w* and the value at the stretch's start that are below *a*. The course still has the entries, and each value cut off stays between the same two ends of sets.

No instant of the window lies between *u* and *v*. Where the window is one interval, *u* and *v* may be put at one instant: with instants of both kinds the course would pass from low to high at one, which is high as the course is continuous from the right. Where there are no high instants, *v* is put at *u*, and where there are no low ones, *u* at *v*. ∎

## 4. Ages

**Claim.** Let the calendar an age is counted on have no `age`, or let the stage be a first stage. Then the constraints for an age hold in exactly the histories in which the entity has it.

**Proof.** *Without `age`* an entity is *n* where its personal time is at least `n L` and less than `(n + 1) L`. This is a bound on the distance of the point from its origin. No history has it below 0, as *n* is not.

*With `age`*, let *o* be the origin of the first stage, *c* the start of the granule of `age`'s unit that holds *o*, and `w = o + P`. The entity is *f* + *n* where the granules that hold *o* and *w* start at least `n L` and less than `(n + 1) L` apart. All granules of the unit have one length and *L* is a whole number of them (`AgeCount`), so `c + n L` starts one. An instant lies at or after it exactly where the start of its granule does. So the condition is `n L <= w - c < (n + 1) L`. A point read from the origin *o'* has `P = t - o'`, so `w - c = (t - o') + (o - c)`, which a link bounds. The base *c* is one node for the stage, and it is a [definition](granules.md#1-the-granule-that-holds-a-point-is-a-definition), so it stands outside the choice of the point's origin. That personal time is not below 0 is asked beside it, as *w* may lie before *o* and in the same granule.

*Where it fails*, no stage holds the instant, or the one meant does and one of the bounds fails. ∎

The ages of an answer are the first age and the whole lengths in the distance from the base, joined over the origins the point may read, over the histories in which personal time is not below 0. So they are exact where [the distance is](search.md#9-where-a-range-and-a-length-are-exact).

`lived` is the personal time at the one point less that at the other, which is the same comparison of two points with a length between them.

## 5. The line of a reading

**Claim.** `StageMap` gives each reading its line, with the choice of stages for the stops that makes it so, or says that it is not known. No reading continues itself.

**Proof.** *No reading continues itself.* Where one may, each reading and each stop has a rank. A stop has the rank of the reading it belongs to, and a later start a greater rank than each stop it is `from`. Ranks round a ring would be greater than themselves. Without a ring the readings have an order in which each comes after its predecessors, which gives ranks.

*One course* (`StageCourse`). In a branch, call a reading a **root** where its start continues no stop, or one read in another branch. Let no start be `from` several stops, and no two starts that share a branch `from` one. Then each reading of the branch has at most one predecessor there. It has at most one successor there, as it has at most one stop. As none continues itself, the readings form paths, each from a root. Let each reading reach one root alone, whichever stages the stops belong to. Then the readings that reach one root are one path in every history, and all of them are on the line of each. What the root continues through other branches is on it as well, and is one reading at each step, as each stop there has one stage.

*Elsewhere* (`StageGraph`) the solver goes through every choice of a stage for each stop that a start is `from`. A choice that gives a stage two stops in one branch, or makes a reading continue itself, is no history's and is left out. For each other the predecessors are followed, and the line is written down as the rule names it. Choices with one line are joined. Where the choices are more than `stage_choices` the lines are not known, and what is read over them is an `unknown`. ∎

## 6. Starts and stops

**Claim.** The constraints for a fluent, for knowing or for believing at a point hold in exactly the histories in which it is true there, and those for its failing in exactly those in which it is false, given what the history has before the first change.

**Proof.** Each change that counts on the line is read at its instant in the reading it counts in, by one of its points, and is absent where the history has it count off the line. By [the proof on the last change](../../spec/AKASHA-5/proof/PROOF.md#1-the-last-change-decides-a-fluent-and-each-reading-gives-one-value) the fluent is true at a point *r* exactly where some start *c* at or before *r* has no stop from *c* to *r*, both included.

*True.* The solver asks for a start at or before *r* such that each stop is absent, or lies strictly before the start, or strictly after *r*. So a stop at the start's personal time, or at *r*, rules the start out, as the rule on ties says.

*False.* It asks for a stop at or before *r* such that each start is absent, or lies at or before the stop, or strictly after *r*. The last stop at or before *r* meets this exactly where no later start does.

*No change.* Else each change is absent or lies strictly after *r*, and the value is the history's. It is that of the branch the line begins in, and with several such branches the fluent holds where each gives it and fails where one does not (`StageMap.beginningBranches`), as [the proof on first values](../../spec/AKASHA-9/proof/PROOF.md#7-a-first-value-goes-with-the-one-who-crosses) has it. `ChoiceTable` keeps one node for each branch and key, whoever reads it. The entity's own `attributes` and `relations` lie before every point, so with them this case does not arise.

*Lapses.* By [the proof on lengths](../../spec/AKASHA-5/proof/PROOF.md#4-only-the-last-starts-length-counts-and-after-a-lapse-the-key-has-no-value), only the lapses of the starts at the last start's personal time count. The solver asks that *r* lies strictly before the lapse of the start taken, and before that of each start that is not strictly before it. The last start meets this exactly where the fluent holds. An earlier start is asked for more, so it lets in nothing. For failing, it asks for a lapse at or before *r* whose start no other start lies strictly after and at or before *r*.

A start of another value of a key is a stop of this one, and an `ends` of a `did` of an event is a stop of knowing the event. In a window, the times from each start to its first stop or lapse are the sets of claim 3. ∎

## 7. What was known before the first change

A history may give an entity an instant at which it came to know something through no recorded way ([the spec on knowledge](../../spec/AKASHA-4/SPEC.md#knowledge-in-one-history)). `UnrecordedInstant` is such an instant, with a truth of whether it is given and the reading it lies in. It is given in the branch of that reading, and [counts along the line](../../spec/AKASHA-9/SPEC.md#knowing-across-branches) of a reading in another branch as the ways do.

**Claim.** In each branch: where two lines of an entity part, each stage on them has an instant of its own, and elsewhere one instant for the entity gives every `knows`, and each way that rests on an instant, what one for each stage may give. A reading of another branch whose line passes through this one reads these same instants. The same holds of believing.

**Proof.** *Where lines part.* The instant of a stage is held by a reading of the stage, not before the start of what is known, and is read on the past of a point's reading alone. A point with no change at or before it knows exactly where some instant of its past lies at or before it. That is the rule after a split: what one body comes to know as it starts, the other did not know when they parted, though both have the personal time of the stop.

*Where none part*, of any two readings in the branch one is among the predecessors of the other. If neither were, neither would be on the other's line, and no line would hold the other. So the pasts lie one in the other, and that one instant says as much as one for each stage is [proven beside the spec](../../spec/AKASHA-4/proof/PROOF.md#6-on-one-line-one-unrecorded-instant-says-as-much-as-one-for-each-stage).

There the solver reads the instant on the whole line. A later reading holds nothing before the stop of an earlier one in personal order, so this differs from the past at one place. Let nothing be lived between a stop and the start `from` it, and let the instant lie at that start. Then the entity knows at the stop, as it would by a recorded source at the start.

*From another branch.* `ChoiceTable` gives an instant one set of nodes, those of the branch it is given in, whichever branch it is read from, and its constraints are written for that branch alone. A reader of the branch *b* gathers the instants of each branch the lines of the entity in *b* pass through, and keeps those that lie in a reading on the line. Such a line may hold only a first part of a line of the other branch. Where the one instant that says as much as all lies in that part, it is read. Where it does not, no reading of that part has one, so there is none to read.

*Of a proposition* an instant is given only where the proposition holds in the instant's branch, as what is known is true. That is asked where knowing is to hold. Where it is to fail it is not asked: a placement with an instant given of what is false there is no history, but the same placement without it is one, and with one instant fewer knowing fails still. ∎

## 8. What a telling rests on

**Claim.** The constraints on the `tells` and `uses` ways hold exactly in the histories the rules on [ways of knowing](../../spec/AKASHA-4/SPEC.md#ways-of-knowing) and on [tellings ahead](../../spec/AKASHA-4/SPEC.md#tellings-ahead) allow.

**Proof.** A way rests on a start or a stop at or before it on its line, or on an unrecorded instant at or before it that is not before the start of what is known. For a `did`, a start or a stop of knowing the event serves as well. This much is asked of every way.

*The order.* `TellingOrder` gives tellings of one thing known ranks. A telling with a rank rests on another with a rank only where that one ends no earlier than the start of each event known, or has the lower rank. It rests on anything else as before.

*From an order to ranks.* Let the tellings ahead have an order as the rule asks. Give each its place as its rank, and all others one rank above. A telling ahead rests on a beginning, or on one of lower rank. One that is not ahead may rest on any that is, as its rank is above, and on one that is not, as that ends late enough.

*From ranks to an order.* Order the tellings ahead by their ranks. One that rests on another told ahead rests on one of lower rank. By [the proof on tellings ahead](../../spec/AKASHA-4/proof/PROOF.md#5-tellings-ahead-have-an-order-exactly-where-each-leads-back-to-a-beginning) such an order exists exactly where each telling leads back to a beginning.

*Only some have a rank.* Join a telling to each whose learner is its teller, whatever the branches. A telling that no other leads to, or that leads to no other, is taken away, as long as there is one. None that lies in a ring is ever taken, as its neighbours in the ring are left. Let the tellings left meet the constraints with ranks, and let each telling pick what it rests on. A ring of picks among tellings ahead would lie in what is left, and ranks would fall all round it. So there is no ring, and the picks have an order.

*One for each branch.* A telling has a rank in each branch its event holds in, and a source read in another branch has the rank it has there. So two branches may order the same tellings each in its own way. ∎

This is a level ranking (Niemelä, "Stable models and difference logic", 2008). A ring is refuted by the bounds alone, as strict bounds round it add up to less than 0.

## 9. One support for each teller

**Claim.** In a branch, let every teller of the tellings that have a rank have one reading on its lines and no lived stretch. Then the constraints of claim 8 may be asked once for each teller (`KnowingSupport`): it has one instant *f*, at or before all it tells, and one rank *g*, below those of all it tells, and this instant and rank rest on what a way would.

**Proof.** Personal time is here world time less one number, so one order serves all ways of a teller.

*From the support.* What *f* rests on lies at or before *f*, so at or before each way of the teller. If it is a telling ahead, its rank is below *g*, so below that of each telling of the teller.

*To the support.* Let the constraints of claim 8 hold. Every telling ahead then leads back to a beginning, so it is reached at a step: beginnings at step 0, and a telling one step after the first it may rest on. For each teller take the earliest of its changes and instants that are a beginning or are reached, and of those at one instant one of the least step. Let *f* be its instant and *e* its step. Each way of the teller rests on something reached at or before it, so *f* is at or before it.

Let what is taken for *y* be a telling ahead by *z*. It was reached through something of *z* at or before its way, of a lower step. Its way is not after its point, which is *f* of *y*. So *f* of *z* is no later than *f* of *y*, and where the two are equal *e* of *z* is less than *e* of *y*. So the pairs of *f* and *e* fall from *y* to *z*. Give tellers *g* in the order of these pairs, the telling taken for *y* a rank between *g* of *z* and *g* of *y*, and every other telling a rank above all. ∎

It would not hold of one who goes back in time, as what is later in world time may be the beginning of what is earlier. There each way rests on its own.

The ranks and these instants are no part of a history. The network holds them as nodes it [defines](search.md#6-the-search-loses-no-choice), and no other constraint reads them.

## What it rests on

| assumption | kept by |
|---|---|
| Which stage a reference means, and which stage a stop belongs to | `StagePick`; [stage picks](stage-picks.md) |
| A stop node that no stop is picked for is read past every instant | `PickedStopTable`, `PickedStopTableTests` |
| A point read again inside a stretch has the origin it had | `LivedStretchInterior`, `LivedStretchInteriorTests` |
| An event a `from` names holds one stop of the entity, in the start's branch or in one other | the reference phase |
| Every granule of a calendar's first unit has one length, and `age`'s unit divides it | `AgeCount`, `AgeReaderTests` |
| A learning through an event selector is never told ahead, as a selector picks events that start no later than it ends | `KnowledgeReader` |
| Two starts of one event and stage with different values are refused | the shape phase |

## Not proven

- *Ages by `age` in a later stage.* The specs say two things. [The one on calendars](../../spec/AKASHA-3/SPEC.md#the-calendar-record) counts from the granule that holds the personal origin of the stage counted, where its personal time run back from there would be 0, and the solver does so. [The one on points](../../spec/AKASHA-8/SPEC.md#ranges-lengths-and-ages) counts from the granule that holds the origin, the start of the entity's first stage. The two may differ by one. Let a year have ten days and count ages by the year from 1. Let a girl be born on the fifth day of year 1, leave 17 days after, and arrive on the tenth day of year 5, with nothing lived between. She is 3 when she leaves. When she arrives she is 2 by the first, as the solver says, and 3 by the second.
- *A course that jumps just after an instant.* The rule lets personal time have one value at an instant inside a lived stretch and a greater one at every later instant. Claims 2 and 3 leave such a course out. It matters only where a value is read at the instant and a window starts just after it: that a sleeper is 1 at an event, and 1 at no instant after it, is refused inside a stretch, though the rule allows it.
- *An effect at the end of an event that begins a stage, where the stage has stopped by then.* The stage goes on in another, and the reference names no `stage`. The change is read at the personal time the stage would have had if it had gone on, not at that of its stop. With `stage` it is read at the stop.
- *The point of a lapse in world time*, the first instant with its personal time, across a lived stretch.
- *How long it takes.* Where a teller of a ring has more than one stage each way rests on its own, and tellings without dates may have many orders.
