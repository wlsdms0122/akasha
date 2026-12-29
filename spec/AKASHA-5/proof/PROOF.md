# Proofs of AKASHA-5

This page proves what [AKASHA-5](../SPEC.md) claims of every fluent, lapse and recurrence and does not show in place: that a fluent has one value, that a key has at most one, that nothing changes without a record, what a length does, and that occurrences follow one another. It binds nothing and decides nothing. Where a sentence here is at odds with the spec, the sentence here is wrong.

## Notation

- All is read in one history, in one branch, and on one **line** of an entity's stages ([AKASHA-8](../../AKASHA-8/SPEC.md#stages-and-personal-time)). The changes read at an instant are those that count in the past of the stage read there. They are finitely many.
- `P(c)` is the personal time of a change *c*. A **reading** is at a personal time *r*, that of the stage read at the instant asked.
- A **key** is one entity and `key`, or one `a`, `relation` and `b`. Its **values** are those an effect may give it, and for a relation the lack of a value is one more. `F(v)` is the fluent of the key with the value *v*. Two values are one where they are equal ([AKASHA-1](../../AKASHA-1/SPEC.md#json-values)).
- An effect that starts `F(v)` at *s* and holds `lasts` has its lapse at `L(s)`. A span lasts no less than 0, so `L(s) >= P(s)`.

## 1. The last change decides a fluent, and each reading gives one value

**Claim.** Let some change of a fluent lie at or before *r*, and let *c* be the greatest personal time of one that does. The fluent is `true` at *r* where a start lies at *c* and no stop does, and `false` otherwise. Where no change lies at or before *r* it has the value the history gives. So it has one value at each reading.

Of [Fluents](../SPEC.md#fluents), the three clauses.

**Proof.** *A stop lies at c.* It is at or before *r* and no start lies after it, so the second clause gives `false`. A start before *c* has that stop after it. A start at *c* has the personal time of a stop, which leaves the fluent stopped. So the first clause does not give `true`.

*No stop lies at c.* Then a start does, and no stop lies after it, so the first clause gives `true`. Each stop at or before *r* lies before *c* and has the start at *c* after it, so the second clause does not apply.

*No change lies at or before r.* Neither of the first two clauses applies, and the third gives the one value of the history. ∎

A start and a stop that tie before *c* decide nothing at *r*. The same clauses give knowing ([AKASHA-4](../../AKASHA-4/SPEC.md#knowledge-in-one-history)) and believing ([AKASHA-2](../../AKASHA-2/SPEC.md#claims)), so the claim holds of these too, but for what their third clause reads.

## 2. A key has at most one value at an instant on one line

**Claim.** At each reading at most one fluent of a key is `true`.

Of [Fluents](../SPEC.md#fluents): of the fluents of one key at most one holds at an instant.

**Proof.** Let `F(v)` and `F(w)` be `true` at *r*, *v* and *w* different.

*Neither has a change at or before r.* Then both have the value the history gives before the first change, and a history makes at most one of a key `true` there.

*One has.* Let the later of their last changes at or before *r* be of `F(w)`, at *c*. By 1 it is a start. A start of `F(w)`, by an effect or by a record's `attributes` or `relations`, is a stop of `F(v)` at the same point. So `F(v)` has a stop at *c*, and no change of it at or before *r* lies after *c*. By 1 it is `false`. ∎

Two starts of different values at one personal time leave neither. The claim is of one line. Where an entity splits and one body is made angry and the other calm, both fluents are `true` at one instant, each read in its own stage.

## 3. Nothing changes without a record

**Claim.** Let two readings of one stage be given, and let no change of a fluent in its past lie after *r* and at or before *r'*, where `r <= r'`. Then the fluent has one value at both readings.

Of [Fluents](../SPEC.md#fluents), and of [the README](../../README.md#foundations), which names the law of inertia.

**Proof.** The changes at or before *r'* are those at or before *r*. By 1 the value follows from these, or, where there are none, is the one the history gives, which is one for the whole time before the first change. ∎

This is the commonsense law of inertia (Shanahan, "The event calculus explained", 1999). A stage does not go back in personal time ([AKASHA-8](../../AKASHA-8/proof/PROOF.md#1-a-stage-has-one-personal-time-at-each-instant-and-it-never-decreases)), so from an instant of a stage to a later one the claim applies as it stands. Three things it does not say:

- *Across a split.* Two bodies are read on two lines, and a change on one need not be on the other.
- *From a stage to one that continues it.* The start of a later stage has the personal time of the stop it is `from`, where nothing is `lived` between. A change at that start is in the past of the later stage alone, so it is read from the start on and not at the stop.
- *Of knowing and believing before the first change.* There a history may let one come to know between two readings with no record ([AKASHA-4](../../AKASHA-4/proof/PROOF.md#1-knowing-has-one-value-at-each-instant)).

## 4. Only the last start's length counts, and after a lapse the key has no value

**Claim (a).** Let `F(v)` have a start at or before *r*, and let *c* be the greatest personal time of one. Then `F(v)` is `true` at *r* exactly where no stop but a lapse lies from *c* to *r*, both included, and no start of `F(v)` at *c* has its lapse at or before *r*.

**Claim (b).** Let the lapse of a start *s* of `F(v)` happen. From the lapse on, no fluent of the key is `true` until the next start of one.

Of [Lapses](../SPEC.md#lapses).

**Proof of (a).** By 1, `F(v)` is `true` at *r* exactly where no stop lies from *c* to *r*. Let no stop but a lapse lie there. It is to be shown that a lapse that happens lies there exactly where some start at *c* has its lapse at or before *r*.

- Let the start *s* at *c* have `L(s) <= r`. No start lies after *c* and at or before *r*, and no other stop does. So no change but a lapse lies after *s* and at or before `L(s)`, and the lapse happens, from *c* to *r*.
- Let the lapse of a start *s* happen from *c* to *r*. `P(s) <= L(s) <= r`, so `P(s) <= c`. Were `P(s) < c`, the start at *c* would lie after *s* and at or before the lapse, and the lapse would not happen. So `P(s) = c`. ∎

**Proof of (b).** A start of another value *w* is a stop of `F(v)`. So as the lapse happens, no start of any value of the key lies after *s* and at or before `L(s)`. At `L(s)` `F(v)` has a stop. Every other fluent of the key has a stop at `P(s)`, by the start *s*, and no start after it. By 1 all are `false` at `L(s)`, and by 3 they stay so until a start. ∎

So a second start with a shorter length ends the state sooner than the first alone would. Let a man be made angry on day 1 for ten days, and on day 3 for three. He is not angry on day 8, and without the second start he is. A second start without `lasts` keeps him angry until a stop. Of two starts at one personal time, the one that lapses first ends it, whether or not the other lapses. And a length of 0 leaves nothing that holds, as the start and the lapse are then one personal time.

Claim (a) uses only when a lapse happens. So it holds of believing a claim, and of knowing an event or a proposition, with their own starts and stops.

## 5. The occurrences of a recurrence follow one another

**Claim.** Let `every` be one span that holds a number above 0, and let each form of `first` that the windows are found from name one granule, its part list, where it has one, being of the form's calendar. Then the window of occurrence *k* + 1 starts no earlier than the window of occurrence *k* ends. So an event is at most one occurrence in a history.

Of [Recurrences](../SPEC.md#recurrences).

**Proof.** Take one form of `first`, and let *g* be its granule. The granule of occurrence *k* is the one the span places after *g* with each number times *k*, *g* itself for *k* = 0. The span times *k* and the span times *k* + 1, each read down to the form's unit, are of one unit. Each number of the first is no more than the like number of the second, and one is less. So the first places an earlier granule ([AKASHA-3](../../AKASHA-3/proof/PROOF.md#7-a-range-that-is-ordered-key-by-key-is-ordered)). Without a part list the windows are these granules, which do not overlap. With one, each is the list's window in its granule, and that ends no later than the window in the next granule of the unit starts ([AKASHA-3](../../AKASHA-3/proof/PROOF.md#4-a-parts-window-is-one-stretch-and-the-windows-of-a-part-follow-one-another)).

Where several forms name granules, an occurrence's window lies in the window each of them gives, so the claim holds of it. Where none does, the granule that holds the first point stands in the place of *g*. The windows are half-open and in order, so one instant lies in at most one of them. ∎

Without its conditions the claim fails. With `every` of 0 days all windows are one. With `every` from one to three days, the third day after the first lies in the windows of occurrences 1, 2 and 3.

## What it rests on

- The changes of a fluent, the clauses and the tie, and that a history makes at most one fluent of a key `true` before its first change: [Fluents](../SPEC.md#fluents).
- When a lapse happens, and where it lies: [Lapses](../SPEC.md#lapses).
- The windows of occurrences: [Recurrences](../SPEC.md#recurrences).
- Lines and personal time: [AKASHA-8](../../AKASHA-8/SPEC.md#personal-time) and its [proofs](../../AKASHA-8/proof/PROOF.md).
- That a span lasts no less than 0, where it places a granule, and windows: [AKASHA-3](../../AKASHA-3/SPEC.md#spans) and its [proofs](../../AKASHA-3/proof/PROOF.md).

## Not proven

- That a fluent an effect starts holds just after it. It need not: another event at the same personal time may stop it, an effect of the same event that means the stage in another way may, or a length of 0.
- That a key has some value. After a lapse it has none (4), and before the first change a history may give it none.
- That an event is one occurrence where `every` is a range, where `first` leaves its granule open, or where a part list is of another calendar. The first two may fail, and the third is not shown.
