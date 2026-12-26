# Stage picks

An entity may be in the world twice at one instant, or not at all, and a record that names it may leave open which of its stages it means. The solver gives each such reference a node that names a stage. This page proves that these nodes leave the choices the rules leave to a history and no others: for a reference in an event, for a stop, for a proposition read at an instant, and for one that fails at every instant of a window. What is read in the stage picked is [personal order](personal-order.md).

## Notation

- A **pick** (`StagePick`) is a list of stages and, where they are more than one, a node. The node lies after `i - 1` and at or before `i`, in distance from node 0, where it names the *i*-th stage.
- A stage **holds** an instant from its start to its stop, both included. `H(t)` are the stages of an entity in a branch that hold *t*.
- Out of world time a stage is **ended** at *t* where its stop is not later than *t*.
- A **set of instants** (`InstantSet`) is made by "all of" and "any of" from intervals and from conditions on the history that hold at every instant or at none. An **edge** is an instant, or the instants just past it.
- A **window** (`StageWindow`) is the set of instants a time allows. It is one interval, or it lies in unions of windows ([Granules](granules.md#6-a-form-that-names-many-windows)) as well.

What a reference means is given by [the spec on points](../../spec/AKASHA-8/SPEC.md#references-to-an-entity), and that a history picks one stage at one instant by [the spec on truth](../../spec/AKASHA-2/SPEC.md#truth).

## 1. A pick has two exact sides

**Claim.** Let a history give a reference a stage among those it may mean. Then "the reference means *s* and *A* holds in *s*, for some *s*" and "the reference means *s* and *A* fails in *s*, for some *s*" are each other's opposite, and the solver writes them so.

**Proof.** The parts a pick's node may lie in are apart, so a value names at most one stage. A value outside all of them names none. Such a value meets neither side, so no history is found by it. That is why the second side is written with a stage named, and not as the negation of the first, which a value that names none would meet. For a value that names one stage, *A* holds or fails in it. Every reading of the reference reads the one node, so they agree. ∎

## 2. A reference in an event

**Claim.** `StageMap` gives a reference in an event the stages the rule allows, and a history of the solver gives it one of these in every branch the event holds in.

**Proof.** With `stage` the reference means that stage. Without it, in an event with exactly one start or stop of the entity, it means the stage begun, or the one the stop belongs to, whose node it then reads. Otherwise the stages are those with a reading in each branch the event holds in, as one stage is meant in all of them. The one named is asked to hold the event, or the presence of the entry, in each of those branches. For an entry of `participants` and for a `location` effect this is a constraint of the record, so where none can there is no history.

For any other reference the solver adds the case that none of these stages holds the event. The entity is then read out of world time (claim 5), in each branch on its own, by a pick of its own there. The two cases exclude each other. A pick that names a stage that does not hold the event, while another does, meets neither, as no history has it. ∎

Each entry and each effect has a node of its own, by the place its record writes it at. So two entries of one entity in one event may mean two stages, as the rule says.

## 3. The stage a stop belongs to

**Claim.** The constraints of the stops hold exactly where each belongs to one stage, in every branch its event holds in, that holds its event, and no stage has two stops in one branch.

**Proof.** The stages a stop may belong to are the one its `stage` names, or else all that are in each branch of its event, less two kinds: one that a stop of a shared branch names, as it would have two, and one started `from` this very stop, as it would continue itself. So none of those left out is lost.

Stops that share a branch and may belong to one stage are taken together, and the ways to give each a stage are listed, without those that give one stage two stops in a shared branch. The constraint of a stop reads the ways of the stops before it and of itself alone. So the constraints of any part of the records say nothing of a record left out, and all together leave the ways of the whole. In each way the stage holds the event, and its stop node lies at the event's end.

*A stage that no stop is picked for* reaches on without end, but it has a stop node where some stop may belong to it. `PickedStopTable` reads each atom over such a node in two cases: as written where a stop is picked for the stage, and else as it holds with the node past every instant. A distance that grows with the node is then above every bound: an upper bound fails and a lower one holds. Where the node is on both sides, or a granule is asked for that holds it, the second case is an `unknown`. ∎

Past the limit `stage_choices` each stop is chosen alone. Two stops of one instant may then be of one stage, and the limit is named.

## 4. One stage at one instant

**Claim.** In a branch, let propositions and questions without `stage` read an entity at the nodes `n1, ..., nk`. The picks the solver gives them are those of the functions that give each instant one stage that holds it, or, where none does, one that may be read out of world time.

**Proof.** The table of picks (`StagePickTable`) has one node for each instant node. For each two it asks that the instants differ, or that they are one and so are the picks.

*From a function*, each pick is the function's value at its instant, and picks at one instant are equal. *To a function*, let equal instants have equal picks. Then the value of the pick at its instant is well defined, and at every other instant any stage that may be meant there is taken. ∎

This is Ackermann's reduction of a function to equalities ("Solvable cases of the decision problem", 1954). The agreement is asked by the later of two readings, so it stands wherever both are read. A reading a history does not use leaves its pick free, and the function's own value meets what is asked of it. An entity with one stage has no node.

At the instant of a stop that is also the instant of a start, both stages hold it, so either may be picked. Where the two are one after the other on one line, they have one personal time there unless the start holds `lived`.

## 5. Out of world time

**Claim.** `OutOfWorldReader` lets the reference read exactly the stages [the rule](../../spec/AKASHA-9/SPEC.md#personal-time-across-branches) gives, and the personal time read is the one it gives.

**Proof.** *Which stage.* A stage is read past its stop where it is ended and each other stage that is ended does not have it among its predecessors. It is read from before its start where no stage is ended and it has none of the others among its predecessors. This is the text of the rule. Whether a reading is among the predecessors of another follows from the stages the stops belong to, through every branch the starts pass. There is always one to read, as [proven beside the spec](../../spec/AKASHA-9/proof/PROOF.md#1-out-of-world-time-there-is-a-stage-to-read-where-the-entity-has-one-in-the-branch). Where there may be several, a pick names one, and claim 1 applies.

*One line needs no pick.* In a branch let at most one stage start anew, and each other be `from` one stop that holds there, no two `from` one. Then [one stage alone is read](../../spec/AKASHA-8/proof/PROOF.md#4-a-line-that-never-splits-or-merges-has-one-last-ended-stage) at each instant, whichever stages the stops belong to. Along the line the ranks of [the readings](personal-order.md#5-the-line-of-a-reading) grow, so where there are ranks one stage comes before another exactly where its rank is less.

*The personal time.* Past the stop it is read at the stop where a start in the branch is `from` it, and else at the instant, from the origin after the last lived stretch the stage holds. That is the value at the stop, grown by the time since. Before every start it is read from the stage's origin, which is its personal time run back.

*With `stage`* a proposition asks that the stage holds the instant, and fails where it does not. In an event the stage named is read as if the entity had no other, which is the same reader over that one stage. ∎

A change read at a stop may hold `lasts`. Its lapse lies as long after the event's end, in the solver's nodes, as the span lasts. So such a reading is given an origin of its own, as far before the event's end as the stop lies after the stage's. The lapse then has the personal time of the stop grown by the length.

## 6. When a window misses a stretch

A proposition holds in a stage from a personal time *a* up to but not including the first end at or after *a*. Outside a lived stretch personal time runs with world time, so this is an interval of world time.

**Claim.** Let `a <= b`. A window that is one interval has no instant from *a* up to *b* exactly where it is empty, or lies wholly before *a*, or wholly at or after *b*, or *b* is *a*.

**Proof.** Each of the four leaves none. For the other way let the window be none of them. It has an instant *t* that is not before *a* and an instant *u* before *b*. If `t < b` or `u >= a`, that one lies between them. Else `u < a < b <= t`, and as the window is one interval it holds *a*. ∎

The last of the four is a start and a stop at one personal time, which leave what they start stopped. Of several ends the first at or after *a* counts. The parts from *a* up to each end lie one in the other, so the window misses the least exactly where it misses one of them. An end before *a* ends nothing, but for what a history gives before the first change, where a change before the instant leaves nothing of it.

**A window that is no interval is read at its first instants.** Let a set of instants be made of intervals, and let finitely many windows of the unions lie in each bounded stretch. Let the set and the window share an instant *t*. Go back from *t* to the last lower bound at or before it, of the set or of the interval the window lies in. From that bound to *t* nothing but the unions decides what is shared. So the first shared instant from there on is the bound itself, or just past it where it is not allowed, or the first start of a window at or past it. Where no such bound lies before *t*, it is the start of the first window of a union, or the shared instants go back without end. So they share an instant exactly where one of these edges lies in both, or both go back without end. The solver asks this of each lower bound with the starts near it, of the first window of each union, and of the instants before every bound. ∎

## 7. Failing at every instant of a window

A proposition over a time is true where it holds at some instant the time allows, in the stage picked at that instant. So it is false where at each instant it fails in the stage picked there. Let `U1, ..., Um` be propositions a history has failing, each over its own window (`WindowRule`).

**Claim.** The constraints of `SharedStageReader` and `StagePickTable` hold exactly where one function picks a stage at each instant such that every *U* fails at each instant of its window, and it has the picks read at single instants.

**Proof.** A **choice** gives each entity these propositions read one stage as holding the instant, or none as holding it, with a stage read out of world time where that is picked. A choice is **ruled out** at *t* where a stage it gives does not hold *t*, or it gives none and one holds *t*, or the stage it gives out of world time is not one to read there, or some *U* whose window holds *t* holds there in the stages it gives.

*Instant by instant.* What a history picks at one instant does not bind it at another. So where no pick is read, there is a function as claimed exactly where no instant has every choice ruled out. That is a set of instants that is to be empty: all of the choices, and for each any of the ways it is ruled out. By claim 6 it is asked at finitely many edges.

*Where a pick is read* the choice is the history's. Each such instant is asked of each *U*: it lies outside the window, or *U* fails there in the stages picked. The table holds each new pick to the rules made before it, and each new rule to the picks made before it. Such an instant is also asked not to have every choice ruled out, which loses nothing, as the choice made there is not. So the picks at the instants read, and any choice left at every other, make up the function. By claim 4 equal instants have equal picks.

*Several propositions.* Rules are taken one after another. At an instant that has every choice ruled out take the rule that was taken last of those needed. When it is taken, it is asked with the rules before it that read an entity in common with it, directly or through others. Those without an entity in common choose apart. A rule whose window is one interval, or is the same time, joins with its window as one more condition. Of rules over other unions of windows each set is asked over the instants its windows share, which are [all given](granules.md#8-the-windows-two-unions-share) or an `unknown`. So the set that rules out every choice is asked.

*Both sides.* The complement of a set is made with "all of" and "any of" exchanged and the opposite of each condition. For a condition that a pick names a stage that is that it names another, by claim 1. Each rule has a truth, which its record makes true. Where a record is left out its rule may be false, and then it binds nothing. ∎

*An entity with one stage, or a line that needs no pick out of world time*, is asked stage by stage. In world time the window is held to the stage. Out of it, it is held to the instants no stage holds, before every start or past the stop of the stage read. No stage is ended and none holds *t* exactly where *t* is before every start: not ended is before the stop, and a stage not ended that does not hold *t* starts after it.

## 8. A window and a stage with a lived stretch

**Claim.** Let one stage of an entity have lived stretches and let the entity be the only one these propositions read. Claim 7 then holds as well, over the courses [personal order](personal-order.md#3-a-window-over-a-lived-stretch) reads.

**Proof.** Call the stage *L*. Where the instants lie at which *U* holds in *L* is not known in world time, but whether *U* fails in *L* at every instant of a given set is. An instant that has every choice ruled out is one of two kinds. Either *L* is ruled out there without any *U* holding in it. This is asked as in claim 7, with *U* holding nowhere in *L*. Or some *U* holds in *L* there, and each choice of another stage is ruled out. For each *U* the solver asks that *U* fails in *L* at every instant of its window at which every other choice is ruled out. This is a set by claim 7. The two are all the ways. ∎

With two such stages that share an instant, each reads the other as an `unknown` where it holds.

## What it rests on

| assumption | kept by |
|---|---|
| Every reading of one reference reads one node | `StagePickTable`, `EventReference`, `StagePickTableTests` |
| Every pick at an instant is made by the table that holds the rules | `StageMap`, `StagePickTable`, `SharedStageReaderTests` |
| An atom that reads a stop node is read through the table of picked stops | `PickedStopTable`, `PickedStopTableTests` |
| A stage's lines and what continues it are known, or read as `unknown` | `StageGraph`, `StageCourse`, `StageGraphTests`, `StageCourseTests` |
| The readings of one point exclude each other, and one of them or its absence holds | `StageTimeReader`, `PersonalPoint` |
| The start of a `from`'s stop is found in one branch | the reference phase |
| The places a history gives outside stays meet the same rules | `PositionBook`; [whereabouts](whereabouts.md) |

## Not proven

- *A stage that an event begins and that stops before the event ends.* The rule gives a reference without `stage` there the stage begun, though that stage does not hold the event's end. The solver reads its personal time at the end as if it had not stopped, also where another stage goes on from the stop. With `stage` it reads the value at the stop, by claim 5. Let a birth take ten days, let the child leave on the fifth, and let the birth's effect give it a mood. On its return on day 20 the mood is `open`, and `true` where the effect names the stage. The rules do not say which personal time the reference without `stage` has.
- *Two stages with lived stretches that share an instant of a window.* What is asked there is an `unknown`, so a truth may be `undecided` with no limit named.
- *Times whose instants are not read as a window.* Where calendars start at points that move against each other, the windows two unions share may not be found. The proposition's failing is then an `unknown`.
- *That few choices are enough.* The choices are the product of the stages of every entity read together, and of the sets of windows. Past `stage_choices` nothing is read of them, and the limit is named.
- *An entity that no reference picks a stage of.* A question then takes each stage that holds the instant, without a node. That is the same set of histories, as nothing else reads the pick.
