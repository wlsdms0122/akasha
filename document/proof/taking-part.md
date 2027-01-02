# Taking part beyond the list

An event with `others` leaves open who took part beyond its `participants`. A history says of each entity whether it did, in which of its stages and in which roles. This page proves that the constraints the solver reads for a `did` leave the histories the rules leave, and no others. That a `did` without `stage` has one truth in every branch the event holds in, and that a stage of one who took part was there in each, follows from the rules alone and is proven [beside the spec](../../spec/AKASHA-9/proof/PROOF.md#8-who-took-part-in-an-event-of-several-branches-was-there-in-each).

## Notation

- *e* is the event, *B* the branches it holds in, one in a world without branches, and *x* an entity. A **role** *r* here is one a `did` names, or `0` for one that names none.
- For a stage *s* of *x* with a reading in *b*, `T(b, s)` is the node of whether *s* took part in *e* in *b* beyond the entries, and `T(b, s, r)` that of whether it did so in the role *r*, with `T(b, s, 0)` always true (`ChoiceTable`).
- `Listed(b, s)` holds where an entry of *e* means *s* in *b* ([Stage picks](stage-picks.md)).
- `There(b, s)` holds where a node of *b*, the **presence** of *s*, is an instant of *e* that *s* holds in *b* and at which `located` of *s* at the place of *e* is true in *b* (`WhereaboutsReader.present`).
- `Beside(b, s, r)` is `T(b, s)`, `T(b, s, r)`, `There(b, s)` and not `Listed(b, s)`.
- The **reading** of "*s* took part in *b* beyond the entries in the role *r*" is, where it holds, `Beside(b, s, r)` and for each other branch *c* of *B* some stage *t* with `Beside(c, t, r)`. Where it fails it is `T(b, s)` or `T(b, s, r)` false, or `Listed(b, s)` (`EventPropositionReader`). A `did` holds where an entry says so or a stage it may be of took part beyond them, and fails where neither is so.

## 1. The placements are the histories

**Claim.** Let some readings stand among constraints that read the nodes `T` and the presences nowhere else, but for what binds the position at a presence. A history that meets what is asked gives a placement that meets the constraints. A placement that meets the constraints gives a history that agrees with it on every other node.

**Proof.** *From a history to a placement.* Set `T(b, s)` true where *s* took part in *b* beyond the entries, and `T(b, s, r)` where it did so in the role *r*. Such a stage is not listed and was there, so put its presence at an instant it was there at. Put every other presence at any instant of *b*, with the position the history has there. Who took part beyond the entries and in which roles is the same in each branch. So where *s* took part in *b* in the role *r*, in each other branch some stage did, and the reading that holds is met. Where *s* did not, one of its nodes is false or it is listed, and the reading that fails is met.

*From a placement to a history.* Say that *r* is **shared** where in each branch *b* of *B* some stage *s* has `Beside(b, s, r)`. Let *s* take part in *b* beyond the entries exactly where `Beside(b, s, 0)` holds and `0` is shared, and in a role *r* where `Beside(b, s, r)` holds and *r* is shared. The rules allow it. Each such stage was there and is not listed. Where *r* is shared some stage has it in every branch, and where it is not none has it in any, so the entity and its roles are the same in all of them.

A reading that holds asks for `Beside(b, s, r)` and that *r* is shared, so *s* took part so. One that fails has `Beside(b, s, r)` false, so *s* did not. ∎

So the truths read over the placements are those over the histories, as far as the positions read in each branch are ([Whereabouts](whereabouts.md)).

## 2. Every branch has to be read

**Claim.** Let the stages of some branches of *B* be read and not those of all. Then a truth found to be `true` or `false` is still right, but one found to be `open` may not be, and records that allow no history may be accepted.

**Proof.** Leaving a constraint out leaves every placement there was and may add some. What holds in all of the greater set holds in the histories, and what fails in all of it fails in them. A placement that was added is no history: in it *x* took part in *e* and no stage of it was there in a branch of *B*. It may be the only one with the `did` true, or the only one there is. ∎

## What it rests on

| assumption | kept by |
|---|---|
| The nodes `T` are read by a `did` alone | `ChoiceTable.participation`, `EventPropositionReader` |
| A presence read twice is one node, in the branch it is of | `ChoiceTable.presence`, `ChoiceTableTests` |
| The position at a presence agrees with every other of the stage in that branch | `PositionBook` |

## Not proven

- That `located` is read rightly in each branch. That is the page on [whereabouts](whereabouts.md).
- That the search ends. One that stops at a limit leaves a truth `undecided`, and the limit is named.
