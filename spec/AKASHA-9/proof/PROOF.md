# Proofs of AKASHA-9

This page proves what [AKASHA-9](../SPEC.md) claims of every world with branches and does not show in place. It binds nothing and decides nothing. Where a sentence here is at odds with the spec, the sentence here is wrong.

## Notation

- `(s, b)` is the reading of the stage *s* in the branch *b*.
- `x < y` says that the reading *x* is among the predecessors of the reading *y*.
- `P(x, t)` is the personal time of the reading *x* at the instant *t*.
- A `from` **steps** from a reading to each of its direct predecessors, the readings of the stages its start is `from`.

The predecessors of a reading are its direct ones and theirs, so `<` is transitive, and no reading is among its own. So `<` is a strict partial order on the readings of an entity, which are finitely many.

## 1. Out of world time there is a stage to read, where the entity has one in the branch

**Claim.** Let an entity have a reading in a branch, and let none of its readings there hold the instant *t*. Then the rule for a reference out of world time gives at least one reading. Where it gives one whose stop is no later than *t*, its personal time goes on from that stop. Otherwise it gives one with a recorded start after *t*, so running back from its start has a start to run from. In one course the same holds of stages.

Of [Personal time across branches](../SPEC.md#personal-time-across-branches), on a reference that means the entity out of world time, and of [AKASHA-8](../../AKASHA-8/SPEC.md#personal-time) on the same.

**Proof.** Let `E` be the readings in the branch whose stop is not later than *t*.

*`E` is not empty.* A finite set that is not empty has, under a strict partial order, an element that is below no other. That is a reading that none of the others in `E` has among its predecessors.

*`E` is empty.* The readings in the branch are finitely many and at least one, so one of them has none of the others among its predecessors. A stage whose start is not recorded reaches back without end. It would hold *t*, or have stopped before *t* and be in `E`, and neither is so. So the start of the reading is recorded. It has not stopped by *t* and does not hold *t*, so it starts after *t*.

In one course every stage but the first continues another, so the first alone has none among its predecessors, and it is the one [AKASHA-8](../../AKASHA-8/SPEC.md#personal-time) names. ∎

An entity whose first stage starts in another branch, and which no start brings into this one, has no reading here ([Existing only in some branches](../SPEC.md#existing-only-in-some-branches)), and the claim says nothing of it.

## 2. Two readings of one stage are on neither's line

**Claim.** Let a stage *s* have readings in two branches *b* and *c*. Neither is among the predecessors of the other. So neither is on the other's line, and neither knows by a way that counts in the other.

Of [Stages across branches](../SPEC.md#stages-across-branches), the sentence that the two readings are separate.

**Proof.** Suppose `(s, c) < (s, b)`. Then steps lead from `(s, b)` to `(s, c)`. Follow them from `(s, b)`, and beside them the steps from `(s, c)` through the same starts and stops. As long as the two walks are at readings `(r, b)` and `(r, c)` of one stage *r*, its start holds in both branches. Let the next step go to the stop *d*.

- *d* holds in *b* and in *c*. The stage *d* belongs to is one stage in every branch *d* holds in. So the walks go on to the readings of that stage in *b* and in *c*, again a pair as before.
- *d* holds in one of *b* and *c* alone, or in neither. A stop that does not hold in a branch of the start and holds in more than one refuses, so *d* holds in one branch, and each of the two readings has the reading there as its predecessor. So both walks step to one reading *x*.

The first walk ends in *c*, so at some step it leaves *b*. At that step or before it the second case is met. So `x < (s, c)`, and the first walk goes on from *x* to `(s, c)`, so *x* is `(s, c)` or `(s, c) < x`. Either way `(s, c)` is among its own predecessors, which no history allows.

A reading's line is its predecessors, itself, and readings of its own branch, so `(s, c)` is not on the line of `(s, b)`. By the same argument with *b* and *c* exchanged, `(s, b)` is not on that of `(s, c)`. A reading knows by the ways that count in its past. ∎

What both stepped from, before the branches part, is on both lines.

## 3. The greatest personal time of the predecessors is that of the stops a start is `from`

**Claim.** The greatest of the personal times of all of a reading's predecessors at their stops is the greatest of those at the stops its start is `from`. It is the least personal time at which the reading can start with every instant its predecessors hold at or before it.

Of [Personal time across branches](../SPEC.md#personal-time-across-branches).

**Proof.** A predecessor that is not direct has its stop named by the start of another predecessor *y*. That start has at least the personal time of the stop, and *y*'s own stop has no less, as personal time does not decrease inside a stage. So going from a predecessor to the next one towards the reading never lowers the personal time at the stop, and the last is a direct one. The rest is the proof of [AKASHA-8](../../AKASHA-8/proof/PROOF.md#2-what-a-stage-continues-lies-before-it-in-personal-order), read over `<`. ∎

## 4. Branches that hold the same records each read as the world without them

**Claim.** Let `W` be a world with no branch record, and let `W'` be `W` with one or more branch records added, where each record holds in every branch. A batch that gives `W'` is accepted exactly where one that gives `W` is, and refuses at the same phase. The histories of each branch of `W'` are the histories of `W`, so each truth, range, length and age in a branch is that of `W`. With one branch record this holds whether or not records name the branch.

Of [The branch record](../SPEC.md#the-branch-record), on a world with no branch record, and of [What holds in a branch](../SPEC.md#what-holds-in-a-branch), on a record without `branches`.

**Proof.** Take a branch *b* of `W'`. It holds the records of `W`, and each rule that reads branches reads there as it does in one course.

- *Stages.* The starts and stops that hold in *b* are those of `W`. A first stage whose start is not recorded is in *b* exactly where no branch holds a start of a first stage, that is where `W` holds none.
- *The graph.* The event of each stop a start is `from` holds in *b*, so the stop is read in *b*. So the predecessors of a reading in *b* are the readings in *b* of the stages it continues, its line is the line of [AKASHA-8](../../AKASHA-8/SPEC.md#stages-and-personal-time), and its personal time and origin are those of the stage. Out of world time 1 gives the same stage as in one course.
- *Knowing, believing and fluents.* Every event holds in *b*, so what is said of an event that does not hold there reaches none. The ways, stops and changes in *b* are those of `W`, on the same lines.
- *Time constraints, counts and checks.* Each record makes in *b* the constraints it makes in `W`. A count of the shape phase is taken over the same records, and a check over the same stages.

*From a history of `W` to one of `W'`.* Take its placement, and in every branch what it fixes. Each constraint of each branch is met. A pick that must be the same in every branch is, as each branch has the same one.

*From a history of `W'` to one of `W`.* Take its placement and what it fixes in *b*. Each constraint of `W` is one of *b* and is met.

So the histories read in *b* are those of `W`. One set is empty exactly where the other is, and a truth, a range, a length and an age are read from the histories alone. A check fails in *b* exactly where it fails in `W`. ∎

So adding a branch to a world whose records name none leaves every truth, range, length and age as it was, and gives the new branch the same ones.

## 5. The names of ids decide no truth

**Claim.** Give every record another id, two records never the same one, and write the new id wherever a field, or a proposition inside one, holds the old one. The new world is accepted exactly where the old one is, and refuses at the same phase. Its histories are those of the old one, and so is each truth, range, length and age.

Of [The branch record](../SPEC.md#the-branch-record), that Akasha computes nothing from what a branch is called or came from.

**Proof.** The rules read an id in one way: to find the record it names, and so to tell whether two ids are the same. The new ids are the same exactly where the old ones are, and name the same records, renamed. So the forms, the references, the constraints and what a history fixes go over one to one, a history of the one world is a history of the other, and by induction on its form each proposition has the same truth in both. That is so for a stage as well, which is named by the id of an event, and for a stage a history picks: the rule for a reference out of world time orders stages by what they continue and not by their ids. ∎

Ids are also compared by their order, and there a new name may change what is shown: the order of a list, which of several minimal conflicting sets or grounds is named, as records are dropped in the order of their ids ([AKASHA-1](../../AKASHA-1/SPEC.md#validation), [AKASHA-6](../../AKASHA-6/SPEC.md)), and which of several equal routes a reason names ([AKASHA-11](../../AKASHA-11/SPEC.md#checks)). None of them is a truth.

## 6. What one knew by no recorded way goes with her, and with nobody else

Let `i(j, c)` be the instant a history gives the reading `(j, c)` at which *x* came to know *k* through no recorded way, where it gives one. It gives one only where *k* holds in *c*.

**Claim.** Let no change of *x* knowing *k* lie in the past of a reading *r* at or before a personal time *t*. Then *x* knows *k* at *r* and *t* exactly where some `i(j, c)` with `(j, c)` in the past of *r* lies at or before *t*, and *k*, where it is a proposition, holds in the branch of *r*. So:

- **(a)** Where *x* knew *k* so at the stop of a reading, each reading with that one among its predecessors gives *k* as known too, with no change between and, for a proposition, where it holds in that branch as well.
- **(b)** Let *k* be an event that does not hold in *b*, and let no predecessor of the reading *r* of *b* be of a branch it holds in. Where no record gives a way that counts in the past of *r*, *x* does not know *k* at *r* in any history.

Of [Knowing across branches](../SPEC.md#knowing-across-branches).

**Proof.** The claim is the last clause of [Knowledge in one history](../../AKASHA-4/SPEC.md#knowledge-in-one-history), read over the past this spec gives. (a) An instant at or before the stop of a predecessor lies at or before every instant of the reading by [AKASHA-8, 2](../../AKASHA-8/proof/PROOF.md#2-what-a-stage-continues-lies-before-it-in-personal-order), read over `<`, and is in its past. (b) The past holds *r* and its predecessors, each in a branch *k* does not hold in, and no history gives any of them an instant. Without a way there is no source either. ∎

By 2 the reading of the same stage in the branch she came to, where she never left, is on neither's line, so it learns nothing by this.

## 7. A first value goes with the one who crosses

A **beginning** of a reading *r* is *r* where it has no predecessor, or a predecessor of it that has none. Let `v(b, k)` be the value a history gives the key *k* in the branch *b* before its first change, or none.

**Claim.** Let no change of *k* in the past of *r* lie at or before a personal time *t*. Then a fluent of *k* with the value *u* holds at *r* and *t* exactly where `v(b, k)` is *u* for each branch *b* of a beginning of *r*. So *k* has at most one value there. Let *r* be a predecessor of *s*, both with the same beginnings, and let no change of *k* lie in the past of *r* at or before its stop, nor in that of *s* at or before *t*. Then *k* has at *s* and *t* the value it had at the stop of *r*.

Of [Personal time across branches](../SPEC.md#personal-time-across-branches), on a value before the first change.

**Proof.** The first sentence is the rule. *r* has a beginning, as its predecessors are finitely many and none is among its own, so two values at once would both be `v(b, k)` for one *b*. The last sentence follows, as both readings read the values of the same beginnings. ∎

That a value holds only where every beginning gives it is the rule on ties of [AKASHA-5](../../AKASHA-5/SPEC.md#fluents), with each `v(b, k)` read as a start before every change: a start of one value stops every other, and a start and a stop at one personal time leave a fluent stopped. A line has several beginnings only after a start `from` several stops.

## 8. Who took part in an event of several branches was there in each

Let *e* be an event with `others`, *B* the branches it holds in, and *x* an entity. In a branch *b* of *B* a stage *s* of *x* is **beside the list** where no entry of `participants` of *e* means it in *b*. Call *s* **there** in *b*, in a history, where *s* has a reading in *b* that holds an instant of *e* at which `located` of it at the place of *e*, where *e* has one, is true in *b*.

**Claim.** In every history:

- **(a)** A `did` of *x* and *e* without `stage`, with a `role` or without, has one value in all of *B*. So its truth is the same in each branch of *B*.
- **(b)** Where *x* took part in *e* beyond its entries, in every branch of *B* some stage of *x* beside the list was there.

So:

- **(c)** Where some branch of *B* has no history in which a stage of *x* beside the list was there, a `did` of *x* and *e* is what the entries say in every branch of *B*. That is so where *x* has no reading in one of them, and it is then `false` where no entry has *x*.
- **(d)** Let no entry of *e* have *x*. Where a `did` of *x* and *e* is `true` in one branch of *B*, some stage of *x* was there in every one of them, in every history.

Of [What holds in a branch](../SPEC.md#what-holds-in-a-branch), on an event with `others`.

**Proof.** (a) The entries are the same in all of *B*. Whether *x* took part beyond them, and in which roles, is so too, by the section, and by [Truth](../../AKASHA-2/SPEC.md#truth) the value of the `did` is read from these alone in a branch *e* holds in. The histories of a branch are the histories of the world read in it, so what has one value in all of *B* in each history has one truth there.

(b) Let *x* take part in *e* beyond its entries in a history, and let *b* be in *B*. Then *x* does so as *e* is in *b*, in a stage of *b* that no entry means there. By [Truth](../../AKASHA-2/SPEC.md#truth) a stage may take part only where it holds an instant of *e* at which `located` of it at the place of *e* is true, and in *b* both are read in *b*. So it was there.

(c) By (b) no history has *x* take part beyond its entries. (d) By (a) every history has *x* take part in every branch of *B*, and with no entry it is beyond them, so (b) gives the stage. ∎

A `did` with `stage` may differ from branch to branch. One who lives the day anew in each is there in each in another stage.

## What it rests on

- What holds in a branch, that a pick in an event of several branches is made in each and who took part beyond its list is the same in all of them, and the histories: [What holds in a branch](../SPEC.md#what-holds-in-a-branch), [Histories](../SPEC.md#histories).
- Readings, predecessors and that none is among its own: [Stages across branches](../SPEC.md#stages-across-branches).
- The line and personal time: [Personal time across branches](../SPEC.md#personal-time-across-branches), and [AKASHA-8](../../AKASHA-8/SPEC.md#personal-time) with its [proofs](../../AKASHA-8/proof/PROOF.md).
- Knowing: [Knowing across branches](../SPEC.md#knowing-across-branches).
- Who may take part beyond an event's list: [AKASHA-2](../../AKASHA-2/SPEC.md#truth).

## Not proven

- That everything a predecessor gives lies before the start that continues it. It holds of what the predecessor's stage holds. An event of the branch she left may still give her something after she left, and it counts at her personal time at the stop grown by the length since, unless a start of that same branch is `from` the stop. So it may lie after instants of the stage she crossed to.
- That an entity with no reading in a branch can be read there. 1 leaves it out.
