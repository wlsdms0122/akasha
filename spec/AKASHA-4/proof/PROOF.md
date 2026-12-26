# Proofs of AKASHA-4

This page proves what [AKASHA-4](../SPEC.md) claims of every knower and does not show in place: that knowing has one value, what a later stage keeps, what knowing an event gives, when tellings of what is to come lead back to a beginning, and what an open source question says. It binds nothing and decides nothing. Where a sentence here is at odds with the spec, the sentence here is wrong.

## Notation

- *x* is an entity, *k* an event *e* or a proposition *p* that may be known. All is read in one history and one branch.
- `P(c)` is the personal time of a source, a stop or a way *c* of *x* and *k*. A **reading** is of a stage *s* of *x* at a personal time *r*.
- The **line** of *s* is that of [AKASHA-8](../../AKASHA-8/SPEC.md#stages-and-personal-time): what *s* continues, *s*, and what continues *s*. The **past** of *s* is *s* and what it continues.
- A **change** is a source or a stop on the line. `i(j)` is the instant at which the history has *x* come to know *k* in the stage *j* through no recorded way before the first change, where it gives one. It **counts** for *s* where *j* is on the line of *s* and, where *x* has two stages neither of which is on the other's line, only where *j* is in the past of *s*.

## 1. Knowing has one value at each instant

**Claim.** Let some change lie at or before *r*, and let *c* be the greatest personal time of one that does. Then *x* knows *k* at the reading exactly where a source lies at *c* and no stop does. Where no change lies at or before *r*, *x* knows *k* exactly where some `i(j)` that counts for *s* lies at or before *r*. A `knows` of a proposition has one value as well.

Of [Knowledge in one history](../SPEC.md#knowledge-in-one-history).

**Proof.** The first part is [AKASHA-5, 1](../../AKASHA-5/proof/PROOF.md#1-the-last-change-decides-a-fluent-and-each-reading-gives-one-value), as the clauses are the same. The second is the third clause, where an instant is read on the line, and after a split in its own stage and those after it alone. A `knows` that *p* is `true` where *p* is, and *x* knows an event of which *p* is a `did` or the fluent of *x* and *p* is `true`. Each of these has one value, so it has. ∎

So with no change between two readings of one stage knowing never ends, and it begins only before the first change, where a history gives an instant. From the first change on, nothing but a record begins it.

## 2. A later stage knows what an earlier one came to know, with no stop between

**Claim.** Let a source *c* count in the stage *j* at an instant *j* holds, and let *s* be *j* or continue it. At each reading of *s* at or after `P(c)` with no stop on the line of *s* from `P(c)` to it, *x* knows *k*. Where *s* continues *j*, every reading of *s* is at or after `P(c)`.

Of [Knowledge in one history](../SPEC.md#knowledge-in-one-history), on what a later stage knows.

**Proof.** The last change at or before the reading is at `P(c)` or later. By 1 it is enough that no stop is there, and none is. The rest is [AKASHA-8, 2](../../AKASHA-8/proof/PROOF.md#2-what-a-stage-continues-lies-before-it-in-personal-order). ∎

World time is not read, so it holds of one who goes back to before she learned it. Two boundaries:

- *A merge.* The stop may be another body's. Let one who knows *e* split, let the one body forget it, and let the two merge. The merged stage does not know *e*, though the other body did to its end.
- *The stop before a start.* The claim does not go the other way in general, but it does at one instant. Where nothing is `lived` between a stop and the start `from` it, both have one personal time, and the source of one who takes part in the event of the return counts there. So at the instant of the stop *x* knows the return, however long after it lies. After a split the stage that split knows, at its stop, what one body comes to know by a record as it starts, and the other body does not know it.

## 3. What a statement of knowing, or of not knowing, leaves

**Claim.** *x* does not know *k* at a reading exactly where each source on the line at or before it has a stop at or after the source and at or before the reading, and, where no change lies at or before the reading, no `i(j)` that counts for *s* does. Then also each `tells` and `uses` way of *x* and *k*, in the past of *s*, at or before the reading and before the first change, has such a stop.

Of [Knowledge in one history](../SPEC.md#knowledge-in-one-history), on a statement `not knows`.

**Proof.** *Some change lies at or before the reading.* Let the last lie at *c*. By 1 *x* does not know *k* exactly where a stop lies at *c*. If one does, it is at or after every source at or before the reading. If none does, a source lies at *c* and has no stop at or after it.

*None does.* Then no source does either, and 1 gives the rest.

*A way.* The history gives an `i(j)` at or before a `tells` or `uses` way before the first change, in the way's stage or an earlier one, so in the past of *s*, where it counts for *s*. Were there no change at or before the reading, *x* would know *k* by 1. So there is one, it comes after the way, and the last one is a stop. ∎

A reading whose `stage` names a stage that does not hold the instant is `false` whatever *x* knew ([AKASHA-8](../../AKASHA-8/SPEC.md#personal-time)), so there a statement `not knows` leaves every history.

## 4. Knowing an event gives each true `did` of it, and forgetting one leaves only what was learned by itself

**Claim.** Let *p* be a `did` of *e* that is `true` in the history.

- **(a)** Where *x* knows *e*, *x* knows *p*.
- **(b)** Let an effect with `ends` stop *x* knowing *p* at *c*. From *c* until the next source of *e* or of *p*, *x* knows neither.
- **(c)** A source of *p* after *c* gives back *p* and not *e*. A source of *e* gives back both.
- **(d)** A lapse of a `learns` of *p* takes *p* from *x* only where *x* does not know *e*, and never takes *e*.

Of [Ways of knowing](../SPEC.md#ways-of-knowing), on a `did` of an event.

**Proof.** (a) is the rule for `knows` that *p*. The stop of (b) is one of the fluent of *x* and *p* and one of the fluent of *x* and *e*, at one point. Until the next source of either, the last change of each is a stop, at *c* or later, so both are `false` by 1. For (c), a source of *p* is no change of the fluent of *x* and *e*, which stays as it was, and a source of *e* gives *p* by (a). For (d), a lapse of a `learns` of *p* is a change of the fluent of *x* and *p* alone. ∎

Another `did` *q* of *e* that *x* knew through *e* alone is not known through it after *c*. It is then what its own fluent gives. With no change of that fluent this is what the history gives, so mostly `open`. Where *x* had learned *q* by itself, *x* still knows it.

In a branch *e* does not hold in, no `did` of *e* is `true`. So one who crosses knows *e* there and no `did` of it there. What she knows of it is a proposition with `in` ([AKASHA-9](../../AKASHA-9/SPEC.md#knowing-across-branches)).

## 5. Tellings ahead have an order exactly where each leads back to a beginning

Fix a history and *k*. Let `A` be the learnings of *k* told ahead, each taken once for each branch its event holds in. They are finitely many. For *t* in `A` let `w(t)` be the `tells` way of its teller. Of what the section lists, call each kind but the second a **beginning**: a source that is not told ahead, a stop, an unrecorded instant that is not too early, and for a `did` any source or stop of the event. Say that *t* **has a beginning** where one of its teller lies at or before `w(t)` in the teller's personal order, and that *t* **may rest on** *u* of `A` where *u* is a source of its teller and lies there.

Let `F` be the least part of `A` that holds each *t* that has a beginning, and each *t* that may rest on a member of `F`.

**Claim.** An order as the section asks for exists exactly where `F` is `A`.

Of [Tellings ahead](../SPEC.md#tellings-ahead).

**Proof.** *Let `F` be `A`.* `F` is built in steps: first those that have a beginning, then at each step those that may rest on one taken before. Order `A` by the step a telling is taken at, those of one step in any way. Each *t* has a beginning or may rest on one of an earlier step.

*Let there be an order.* Suppose some of `A` is not in `F`, and let *t* be the first such in the order. It has no beginning, so it rests on some *u* of `A` earlier in the order. *t* was the first, so *u* is in `F`, and then so is *t*. ∎

This is well-founded support, as in the stable models of logic programs, and the order is a level ranking (Niemelä, "Stable models and difference logic", 2008).

**Followed back, each telling ahead ends at a beginning.** Let each *t* that has no beginning take one it may rest on, earlier in the order. The order is finite, so the way back ends, and it ends at one with a beginning. ∎

**A ring that leads to none has no order.** Let `R` be a part of `A` that is not empty, with no beginning for any member and with nothing outside `R` that a member may rest on. No step takes a first member of `R`, so `R` lies outside `F`. ∎ Two who tell each other in one event of a day to come are such a ring. So is one alone: a traveller whose younger self learns from her what only that learning gave her.

**A `did` leads on to the event at most once.** For a `did` *p* of *e* a source of *e* is a beginning, and it may itself be told ahead. The tellings of *e* have an order of their own, and what these rest on is of *e*: of the `did`s of *e* it reads the stops alone. So no ring runs through both.

**Knowing ahead without travel.** Let each entity have one stage and no entry hold `lived`. If *x* knows *e* before the start of *e*, then *x* does by an explained learning, or by a telling that leads back to an explained learning or to a stop.

*Proof.* Personal order is then the order of world time. An unrecorded instant and a source by `participant` or `public` are not before the start of *e*, nor is a `learns` source with neither `way` nor `from`. By 1 *x* knows *e* by a source, which so is explained or told ahead. A telling ahead leads back to a beginning no later than itself. That is before the start of *e* as well, so it is an explained learning or a stop. ∎

A stop is a beginning whether or not anything was known before it. Let an event of day 1 have Ann stop knowing the fall of day 30, let Ann tell Bob of it on day 2, and let nothing else be recorded. Ann never knew of the fall in any history, and Bob knows of it from day 2 on. The records ask how Ann came to know it.

## 6. On one line one unrecorded instant says as much as one for each stage

**Claim.** Let of any two stages of *x* one continue the other. For any instants `i(j)` a history may give there is one of them that alone gives the same value to every `knows` of *x* and *k*, and that lies at or before each `tells` and `uses` way that has one of them at or before it.

Of the [Note](../SPEC.md#notes) on the earliest of the instants.

**Proof.** Every stage is on the line of every other, so each `i(j)` counts for each stage. So *x* knows *k* at a reading with no change at or before it exactly where one of them lies at or before it, which is exactly where the least of them in personal order does. The least lies at or before each way that has one of them at or before it. ∎

At one personal time the order of the stages is not read. So where nothing is `lived` between a stop and the next start, one who comes to know *k* so as the later stage starts knows it at the stop.

After a split it fails, since neither body's past holds the other. Let both bodies act, by no recorded way, on an event that came after the split. Each needs an instant of its own.

## 7. Who is not asked how they came to know surely knows

Say that a source **serves** a telling or acting *u* of *x* in a history where it lies at or before *u* on the line of *u*'s stage with no stop at or after the source and at or before *u*. Histories in which *u* is not of *k*, as where a selector does not pick it, are left out. By the section an entry lists *u* where no one source of *k* serves it in every history, nor, for a `did` of *e*, one of *e*.

**Claim.** A telling or acting that no entry lists is one at which *x* knows *k* in every history. The converse does not hold.

Of [Open questions](../SPEC.md#open-questions).

**Proof.** One source serves *u* in every history. No stop lies from it to *u*, so by 1 *x* knows at *u* what it is a source of. Where that is *e* and *k* is a `did` of *e*, *k* is `true`, as telling a proposition or acting on it asserts it, and *x* knows *k* by 4. ∎

*The converse.* Without any source, one who acts on *e* before the first change knows it in every history, and is asked. With sources, let *x* learn *e* at each of two undated events, forget it on day 5 and act on it on day 9, and let a statement say that *x* knows *e* there. In every history one of the two learnings lies between day 5 and day 9. Neither does in all, so *x* is asked though known to know.

So neither a statement that *x* knows *k* nor an instant a history gives closes the question: neither is a source ([AKASHA-2](../../AKASHA-2/SPEC.md#truth)). An entry lists each telling and acting not served, so one source empties it only where it serves them all.

## What it rests on

- The ways, sources and stops, and in which stage each counts: [Ways of knowing](../SPEC.md#ways-of-knowing).
- What a telling ahead rests on: [Tellings ahead](../SPEC.md#tellings-ahead).
- The clauses, and what a history gives before the first change: [Knowledge in one history](../SPEC.md#knowledge-in-one-history).
- Fluents and lapses: [AKASHA-5](../../AKASHA-5/SPEC.md#fluents) and its [proofs](../../AKASHA-5/proof/PROOF.md).
- Lines and personal order: [AKASHA-8](../../AKASHA-8/SPEC.md#personal-time) and its [proofs](../../AKASHA-8/proof/PROOF.md).

## Not proven

- That whoever tells what is to come had once known it. A stop counts as a beginning, and nothing asks that it stopped anything (5).
- That one never knows an event at an instant of world time before it. One who travels may, and so may one who lives nothing over a stretch: over it all her instants have one personal time, and she knows at its start what she learns by its end.
- That beliefs or sayings of what is to come lead back to a beginning. No rule asks it.
- That a source question is asked of all who do not surely know. A telling after a stop is asked about, and that *x* does not know there is `false` or `open` as the records leave it.
