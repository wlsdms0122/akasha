# Proofs of AKASHA-8

This page proves what [AKASHA-8](../SPEC.md) claims of every history, stage and reference and does not show in place, and what its Notes say of components and of whole bounds. It binds nothing and decides nothing. Where a sentence here is at odds with the spec, the sentence here is wrong.

## Notation

- A history gives a value to each of its **members**: every point but instant 0, and everything else [AKASHA-2](../../AKASHA-2/SPEC.md#truth) has a history fix. Instant 0 lies at 0 in every history.
- `start(s)` is the start of a stage *s* and `stop(s)` the end of the event of its stop, where it has one.
- `P(s, t)` is the personal time of *s* at the instant *t*.
- *a* **continues** *s* where it does so through one or more starts.
- Instants and lengths are counted in granules of the reference calendar's last unit.

## 1. A stage has one personal time at each instant, and it never decreases

**Claim.** What a history fixes gives each stage one personal time at each instant it holds, and from an instant of the stage to a later one it does not decrease.

Of [Personal time](../SPEC.md#personal-time).

**Proof.** The stages are finitely many, each but the first continues one or more, and none continues itself. So the stages can be taken in an order in which each comes after those it continues, and the first stage is the first.

*The value at one instant.* For the first stage it is 0 at the origin. For a later stage it is given at its start: the greatest of finitely many values, each of a stage taken before at its stop, which that stage holds, grown by a length `lived` lasts.

*The value elsewhere in the stage.* Between two instants of the stage the personal time grows by the world time outside its lived stretches, and over each lived stretch by the one length the history fixes for it. Lived stretches of one stage do not overlap, so each part of the way is counted once. Inside a stretch the course is fixed by the history. A lived stretch of no length starts and ends at one instant, so only a length lived of 0 leaves one value there, and a history gives no other.

*It does not decrease.* World time grows, a span lasts no less than 0, and inside a stretch the course does not decrease by the rule. ∎

## 2. What a stage continues lies before it in personal order

**Claim.** Let *a* continue *s*. Then `P(s, x) <= P(a, y)` for each instant *x* that *s* holds and each instant *y* that *a* holds. At the start of a stage, the greatest of the values at the stops it is `from` is the least value for which this is so.

Of [Personal time](../SPEC.md#personal-time) and of [Alternatives considered](../SPEC.md#alternatives-considered), "A merge's personal time given by the history".

**Proof.** Let *a* be started `from` the stop of *s*. *s* holds nothing after its stop, so by 1 `P(s, x) <= P(s, stop(s))`. The start of *a* has the greatest of the values at its stops, grown by no less than 0, so `P(s, stop(s)) <= P(a, start(a))`, and by 1 this is at most `P(a, y)`. Through several starts the same holds step by step.

A value for the start of *a* keeps every instant of every stage it is `from` at or before it exactly where it is no less than each of the values at their stops, by 1. The least such value is the greatest of them. ∎

So a change at an instant that a stage which continues *s* holds is never before an instant *s* holds. The two may share a personal time, where nothing is lived between, the one at the stop and the other at the start. *s* reads its past alone, so there too the later stage's change does not count for it ([the past of a stage](../SPEC.md#stages-and-personal-time)). An event before the start of the later stage may name that stage, and its personal time, run back from the start, may lie before instants *s* holds. That *s* does not read it follows from the past alone and not from the order.

In a world of one course what an event outside *s* gives *s* lies no later either. Where a `from` names the stop, a reference after it reads the value at the stop, and one before the start reads less than the value at the start. A lapse is not held to this. It lies at the personal time of its effect's start grown by what `lasts` gives, which may be past the stop ([AKASHA-5](../../AKASHA-5/SPEC.md#lapses)).

## 3. Two stops of an entity in one event belong to two stages

**Claim.** Let an event hold *n* stops of an entity. In every history they belong to *n* stages, each of which holds the event's end. Where fewer stages can hold it, there is no history.

Of [Stages and personal time](../SPEC.md#stages-and-personal-time).

**Proof.** Each `exists` effect with `ends` is a stop, so the event's stops are as many as those effects. Each belongs to one stage that holds its event's end, and a stage has at most one stop, so no two belong to one stage. The rules that say so are time constraints, so where they cannot be met no history is left. ∎

A `from` never has to say which stop of an event it means, as an event it names holds exactly one stop of the entity.

## 4. A line that never splits or merges has one last ended stage

**Claim.** Let each stage of an entity but the first be started `from` one stop, and no two `from` the same. Then of any two stages one continues the other. At an instant at or after some stop, exactly one of the stages whose stop is not later than the instant is continued by none of the others. So a reference that means the entity out of world time there means one stage in each history, and no history has a stage to pick.

Of [Personal time](../SPEC.md#personal-time), on a reference that means the entity out of world time.

**Proof.** Draw an edge from the stage a stop belongs to, to the stage started `from` it. Each stage has at most one edge in, as its start is `from` one stop. It has at most one edge out, as it has at most one stop and at most one stage is started `from` that. No stage continues itself, so the edges form no ring, and the graph is a set of separate paths. Each path begins at a stage with no edge in. The first stage alone has none, so there is one path, and all stages lie on it.

Of a set of stages on one path that is not empty, the last on the path is continued by none of the others, and each of the others is continued by it. ∎

With a split or a merge a history may have to pick. That there is always a stage to pick is proven in [AKASHA-9](../../AKASHA-9/proof/PROOF.md#1-out-of-world-time-there-is-a-stage-to-read-where-the-entity-has-one-in-the-branch), where one course is a case.

## 5. Naming the only stage changes nothing in an event

**Claim.** Let an entity have one stage *S* in every history. A reference to it in an event means the same with `stage` naming *S* as without: the same histories are left, and it reads the same personal time.

Of [Personal time](../SPEC.md#personal-time), the sentence on an honour given to one who has died.

**Proof.** Let *t* be the instant the reference reads.

- *S holds t.* Without `stage` the reference means a stage that holds *t*, and *S* is the only one there is. Both read `P(S, t)`.
- *t is after the stop of S.* Without `stage` it reads the stage ended by then that none of the others continues, which is *S*. With `stage` it reads *S* as if the entity had no other, which is so. Both read the value at the stop, grown by the length since where no `from` names the stop.
- *t is before the start of S.* No stop is that early, so without `stage` the first stage is read, which is *S*, run back from its start. With `stage` the same is read.

An entry of `participants` and a `location` effect ask that the stage they mean holds the entry's presence or the event's end. With one stage that is the same constraint on *S* either way. ∎

In a proposition the two may differ. There a `stage` that does not hold the instant makes an `age`, `lived`, `located`, fluent, `knows` or `believes` `false`. Without it, `knows` read after a death reads what the dead knew.

## 6. The histories are the product of the components

**Claim.** Let two members be in one component where a chain of constraints joins them, each reading two members, a disjunction reading what any of its sides reads. Then the histories are exactly what is made by taking, for each component, any values its own constraints allow. So a history exists where every component allows values, and what is read of one component alone is the same whatever the others hold.

Of the [Note](../SPEC.md#notes) on components.

**Proof.** A constraint reads members of one component alone, as those it reads are joined by it. Instant 0 has one value, so reading it ties nothing. So each constraint is a condition on the values of one component. A choice of values for every member meets all constraints exactly where, for each component, its values meet the constraints on it. That is the product of the sets the components allow. A product of sets is empty exactly where one of them is, and any member of one set occurs beside any member of the others. ∎

These are the independent subproblems of a constraint satisfaction problem. The choices count as members because two records may share one and no point: a statement of a `text` without `truth` and a statement of its `not` have no history together, though each has one alone.

**The length between two components.** Let *a* and *b* be points of two components, `a-` and `a+` the bounds of *a* from instant 0, and `b-` and `b+` those of *b*. The lengths from *a* to *b* reach from `b-` less `a+` to `b+` less `a-`. Every place of *b* occurs with every place of *a*, so the greatest lower bound of the difference is the difference of these bounds. It is reached exactly where some history has *b* at `b-` and some history has *a* at `a+`, as one history then has both. So it is strict where either bound is, and there is none where either is missing. The other end is the same. ∎

## 7. Without ties of personal time every bound is whole

Call a world **untied** where no start of a stage holds `from` and no participant entry holds `lived`. In an untied world an entity has one stage in a course, and its personal time at *t* is *t* less its origin, inside the stage and out of world time alike, as no `from` names a stop.

**Claim.** In an untied world with a reference calendar, the lengths from a point *a* to a point *b* over all histories are a union of whole numbers and of open stretches from one whole number to the next. So each bound of a length is a whole number, and it is strict exactly where no history gives it. The same holds of the instants of a point, so a range begins and ends at starts of granules of the last unit.

Of the [Note](../SPEC.md#notes) on whole bounds, and of [Ranges, lengths and ages](../SPEC.md#ranges-lengths-and-ages).

**Lemma.** Let *f* be an increasing map of the real numbers onto themselves with `f(0) = 0` and `f(t + 1) = f(t) + 1` for every *t*. Moving a history of an untied world by *f* gives a history, in which every proposition has the truth it had.

*Proof.* Every point *p* goes to `f(p)`, and so do the instants a history fixes, such as a coming to know, an origin or a lapse. What a history fixes at an instant *t*, such as the stage a reference means there or a position, is fixed so at `f(t)`. The rules read instants in three ways alone.

- *Order.* `p < q` exactly where `f(p) < f(q)`. Two personal times of one entity are compared as the instants are, as one origin is taken from both.
- *Whether a length is at least, or less than, a whole number.* What a span lasts, the length of an age, a `travel` and a `lasts` are bounded by whole numbers, as a granule of every unit of every calendar is a whole number of granules of the reference calendar's last unit. `p >= q + c` exactly where `f(p) >= f(q + c)`, which is `f(q) + c`. An age and a `lived` read such a length from one instant to another.
- *Which granule or window of a calendar holds an instant.* The granules and windows of a calendar start and end at whole lengths from the point *o* the calendar starts at, instant 0 for the reference calendar. `f(o + c) = f(o) + c`, so `f(p)` lies in the granule, counted from `f(o)`, that *p* lies in counted from *o*.

So every constraint and every proposition reads the same before and after. One that asks for some instant a time allows, or for every one, does so too, as *f* maps the instants allowed onto the instants allowed. ∎

**Proof of the claim.** Let a history give the length `b - a` with `c < b - a < c + 1` for a whole number *c*, and let *x* be any number between 0 and 1. It is to be shown that some *f* of the lemma gives `f(b) - f(a) = c + x`.

Let *a'* and *b'* be what is left of *a* and *b* after the whole number below each, places on a circle of length 1 on which 0 lies too. The arc from *a'* on to *b'* is `b - a - c` long. A map of the circle onto itself that keeps its sense and leaves 0 where it is gives an *f* by carrying whole numbers along, and *c* stays what it is. So it is enough to make that arc *x* long.

- `a' = 0`: put *b'* at *x*.
- `b' = 0`: put *a'* at `1 - x`.
- 0 lies inside the arc: put *a'* at `1 - x/2` and *b'* at `x/2`.
- 0 lies outside the arc: put *a'* at `(1 - x)/2` and *b'* at `(1 + x)/2`.

In each case the places keep their order round the circle, so such a map exists, straight between the places.

So where a history gives one length between *c* and *c* + 1, every length between them is given by some history. The lengths are therefore a union as claimed. Where they are bounded below, there is a least *c* that is given itself or below a stretch that is given. It is the greatest number no length is below, and it is reached exactly where it is given itself. Above is the same. With instant 0 in place of *a* this is the claim on the instants of a point. ∎

Two histories that one *f* carries into each other agree on the whole part of every length and on the order of what is left over, as the valuations of one clock region of a timed automaton do (Alur and Dill, "A theory of timed automata", 1994).

## 8. Ties of personal time give bounds that are not whole

**Claim.** In a world that is not untied, the greatest number no length is below may be a half.

Of [Ranges, lengths and ages](../SPEC.md#ranges-lengths-and-ages), where `least` and `most` are integers, and of the [Note](../SPEC.md#notes) on whole bounds.

**Proof.** Let the calendar count days alone. A traveller's first stage begins at *o* and stops at *q*. Her second starts at *p*, `from` that stop. Statements say that she is 0 at *p* in her first stage and 2 at *q* in her second.

In the first stage her personal time at *p* is `p - o`. In the second it is `q - o` at *p*, and `(q - o) + (q - p)` at *q*. So

```
0 <= p - o < 1
2 <= (q - o) + (q - p) < 3
```

The second less the first is `2 (q - p)`, so `1 < 2 (q - p) < 3`. Every length *x* from *p* to *q* with `1/2 < x < 3/2` is given by a history: put *p* at *o* plus a number that is at least `2 - 2 x`, less than `3 - 2 x`, at least 0 and less than 1, which there is. So the exact lengths are those strictly between a half and one and a half. `least` is 0 and `most` is 2, both strict. ∎

The lemma of 7 fails here because the condition adds two lengths, and *f* need not keep whether a sum of two lengths is at least a whole number. An entity that travels back twice between the same two instants adds three of them, and a bound may then be a third.

## 9. Without a reference calendar every bound is 0

**Claim.** In a world without a reference calendar, each bound of a length is 0, strict or not, or there is none, and every range is unbounded on both sides.

Of the [Note](../SPEC.md#notes) on whole bounds.

**Proof.** Such a world holds no date, span, part list or `age` proposition ([AKASHA-3](../../AKASHA-3/SPEC.md#the-calendar-record)). So its rules read instants and personal times by order alone, and no `lived` or `lasts` gives a length. For a number `k > 0` and any *m*, move every instant *t* of a history to `k t + m`. By 1 every personal time is made of lengths of world time by adding, and by taking the greatest, so each becomes *k* times what it was. Every order stays. So the result is a history.

So the lengths from *a* to *b* hold with each length each of its multiples by a number above 0. Such a set is made of 0, all numbers above 0, and all numbers below 0, each whole or not at all. So a bound on either side is 0 or missing, and it is strict where 0 is not in the set. As *m* is free, no point is bounded on either side. ∎

## 10. The earliest places of the points

Let the calendars start at fixed instants, and let every constraint be one of these three, over points and starts of granules: a bound on a difference, `p - q <= c` or `p - q < c`; *g* is the start of the granule of a unit that holds *p*; *h* is the start of the granule *n* after the one that starts at *g*.

**Claim (a).** From two histories, giving every point the earlier of its two places is a history, and so is giving every point the later.

**Claim (b).** Let the bounds on all differences, those from instant 0 among them, be such that no two of them together give a narrower one, no point has a bound below 0 to itself, and no granule constraint narrows a bound of its points. Let every point be bounded below. Then for every length above 0, however small, there is a history that puts every point at its earliest place or after it by less than that length, and at the place itself where the bound is not strict. The latest places are the same with the order turned round.

Of the [Note](../SPEC.md#notes) on simple temporal networks.

**Proof of (a).** For `p - q <= c`, let the earlier place of *q* be that of the first history. The earlier place of *p* is no later than its place there, which is at most *c* after it. A strict bound is the same. The other two constraints say that one point is `F` of another, where `F` never decreases as its argument grows. The earlier of `F(p1)` and `F(p2)` is then `F` of the earlier of `p1` and `p2`. The later place is the same with the order turned round. ∎

In the standard terms each constraint is min-closed and max-closed (Jeavons and Cooper, "Tractable constraints on ordered domains", 1995). A calendar that starts at a point *o* gives a start `o + F(p - o)`, which may grow when *o* gets smaller, so the proof does not reach it.

**Proof of (b).** Let `e(p)` be the earliest place of *p*. Say that *p* **presses on** *q* where `q - p < e(q) - e(p)` is one of the bounds, so *p* must lie further past its earliest place than *q* does. Let instant 0 count as a point with `e` 0.

- *This is a strict order.* If *p* presses on *q* and *q* on *r*, the two bounds add up to `r - p < e(r) - e(p)`, so *p* presses on *r*. If *p* pressed on itself, it would have a bound below 0 to itself.
- *A point that presses on another has a strict earliest place.* Adding `0 - q <= - e(q)` to the bound gives `0 - p < - e(p)`.

Let the **rank** of *p* be the length of the longest chain of points each pressing on the next that begins at *p*, and put *p* at `e(p)` plus its rank times *d*, *d* being small. By the second point *p* is at `e(p)` itself where that bound is not strict.

*Differences.* Take a bound on `q - p`. Where it is above `e(q) - e(p)` it is met for *d* small enough. It is never below, as the bound and that of *q* would then give *p* a later earliest place. Where it is equal and strict, *p* presses on *q*, so the rank of *p* is the greater, and the bound is met. Where it is equal and not strict, whatever *q* presses on *p* presses on too, by adding the two bounds, so the rank of *p* is no less, and the bound is met.

*Granules.* Let *g* be the start of the granule that holds *p*. As no constraint narrows a bound, `e(g)` is a start and is not strict, `e(g) <= e(p)`, and `e(g)` is no earlier than the start of the granule that holds `e(p)`. So it is that start. *g* is put at `e(g)`, and *p*, at `e(p)` or a little after, lies in the same granule. For *h*, the granule *n* after the one at *g*, `e(h)` is the start *n* after `e(g)`, neither is strict, and both are put there. ∎

## What it rests on

- Points, histories and the lengths between points: [Points](../SPEC.md#points), [Ranges, lengths and ages](../SPEC.md#ranges-lengths-and-ages).
- Stages, their stops and the graph, that no stage continues itself among them: [Stages and personal time](../SPEC.md#stages-and-personal-time), [References to an entity](../SPEC.md#references-to-an-entity), [Personal time](../SPEC.md#personal-time).
- What a history fixes: [AKASHA-2](../../AKASHA-2/SPEC.md#truth).
- Granules, windows and spans, and that a granule of every unit is a whole number of granules of the last one: [AKASHA-3](../../AKASHA-3/SPEC.md#instants-and-granules) and its [proofs](../../AKASHA-3/proof/PROOF.md).
- Lapses: [AKASHA-5](../../AKASHA-5/SPEC.md#lapses). Travel times: [AKASHA-11](../../AKASHA-11/SPEC.md).

## Not proven

- That bounds rounded to calendar boundaries stop moving. The spec says that this is a reading and not a proof.
- That such bounds are exact where a calendar starts at a point. They need not be: such an alignment is a condition on two points, and the earliest places may be no history. The spec decides by branching there.
- That a few windows stand for all where nothing bounds the point they place. The spec says the same of it. That finitely many windows lie inside a bound is proven for partial dates in [AKASHA-3](../../AKASHA-3/proof/PROOF.md#3-a-partial-date-names-the-same-granules-in-every-granule-of-the-first-unit).
- What the bounds of a length may be in a world that is not untied, beyond that they need not be whole.
- That later stages always bring such bounds. They do not: where no condition compares personal times across a `from`, 7 holds as it stands.
