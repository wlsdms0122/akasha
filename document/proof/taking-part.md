# Taking part beyond the list

An event with `others` leaves open who took part beyond its `participants`. A history says of each stage whether it did, and in which roles. This page proves that the constraints the solver reads for a `did` of such an entity leave the histories the rules leave, and no others. That a `did` has one truth in every branch the event holds in, and that one who took part was there in each, follows from the rules alone and is proven [beside the spec](../../spec/AKASHA-9/proof/PROOF.md#8-who-took-part-in-an-event-of-several-branches-was-there-in-each).

## Notation

- *e* is the event, *B* the branches it holds in, one in a world without branches, and *s* a stage of an entity none of the entries of *e* has.
- `T` is the node of whether *s* took part in *e*, and `T(r)` that of whether it did so in the role *r*. Each is one node in all of *B* (`ChoiceTable`).
- `There(b)` holds where a node of the branch *b*, the **presence** of *s*, is an instant of *e* that *s* holds in *b* and at which `located` of *s* at the place of *e* is true in *b* (`WhereaboutsReader.present`).
- A **reading** is what the solver reads of the `did`: `T` and `There(b)` for each *b* of *B* where it holds, and `T` false where it fails. With a role *r* it is `T`, `T(r)` and each `There(b)` where it holds, and `T` or `T(r)` false where it fails (`EventPropositionReader`). Where *s* has no reading in some branch of *B*, the `did` is false.

## 1. The placements are the histories

**Claim.** Let some readings stand among constraints that read `T`, `T(r)` and the presences nowhere else, but for what binds the position at a presence. A history that meets what is asked gives a placement that meets the constraints. A placement that meets the constraints gives a history that agrees with it on every other node.

**Proof.** *From a history to a placement.* Set `T` true where *s* took part, and `T(r)` where it did so in the role *r*. Where it took part, it was there in each *b* of *B*, by the rule read in *b*. Put the presence of *b* at such an instant. Where it did not, put it at any instant of *b*, with the position the history has there. Then a `did` that is true in the history meets the reading where it holds, and one that is false meets the reading where it fails.

*From a placement to a history.* Let *s* take part exactly where `T` is true and every `There(b)` holds, and in the role *r* where `T(r)` is true as well. The rules allow it: *s* was there in each branch of *B*, and what is said of *e* is one for all of them. A reading that holds in the placement holds in this history, as it asks for just this. One that fails has `T` or `T(r)` false, so the `did` is false in the history too. Where `T` is true and some `There(b)` fails, the history has *s* take no part. No reading that holds is lost by it, as one that holds asks for every `There(b)`. ∎

So the truths read over the placements are those over the histories, as far as the positions read in each branch are ([Whereabouts](whereabouts.md)).

## 2. Every branch has to be read

**Claim.** Let `There(b)` be read for some branches of *B* and not for all. Then a truth found to be `true` or `false` is still right, but one found to be `open` may not be, and records that allow no history may be accepted.

**Proof.** Leaving a constraint out leaves every placement there was and may add some. What holds in all of the greater set holds in the histories, and what fails in all of it fails in them. A placement that was added is no history: in it *s* took part in *e* and was not there in a branch of *B*. It may be the only one with the `did` true, or the only one there is. ∎

## What it rests on

| assumption | kept by |
|---|---|
| `T` and `T(r)` are read by a `did` alone | `ChoiceTable.participation`, `EventPropositionReader` |
| A presence read twice is one node, in the branch it is of | `ChoiceTable.presence`, `ChoiceTableTests` |
| The position at a presence agrees with every other of the stage in that branch | `PositionBook` |

## Not proven

- That `located` is read rightly in each branch. That is the page on [whereabouts](whereabouts.md).
- That the search ends. One that stops at a limit leaves a truth `undecided`, and the limit is named.
