# Fit

A `fit` asks where a point of an event could lie if its own time did not hold it. The solver leaves out what the event says of the point, projects the histories that remain onto the point, once for the time phase and once for each pair of stays the `travel` check reads, and intersects. This page proves that a stretch it gives holds only instants where the point can lie, and that an instant it leaves out of both lists is one where the point cannot lie.

## Notation

- `x` is the point asked for.
- `H` is the set of histories of the world without the constraints the event's own `time`, `duration` and `end` put on `x`. `H(t)` are those with `x` at *t*.
- A **pair** is two stays at two places that may be of one stage, with that stage, in one branch. It **passes** in a history where it does not fail `travel` there, also where one of the two is of another stage.
- `F` is the set of instants *t* such that the world with `x` at *t* passes the time phase and the checks phase.
- `S` is what the answer gives as `stretches`, and `U` what it gives as `undecided`.
- A **cell** (`CellInterval`) is one whole instant, or all the instants strictly between two whole ones that follow each other. Instants are counted in granules of the reference calendar's last unit.

What a `fit` answers is given by [the spec on questions](../../spec/AKASHA-6/SPEC.md#fit). What has to be shown is `S <= F <= S u U`, where `<=` says that one set lies in another and `u` is the union.

## 1. The world with the point released

**Claim.** The constraints `TimePhase` reads with `x` released hold in exactly the histories of `H`.

**Proof.** The constraints of an event are read one field at a time. `time` places the start, and the end as well where neither `duration` nor `end` is given. `duration` bounds the two against each other. `end` places the end. With the start released, the membership of the start in `time` and the bound of `duration` are left out, and with the end released its membership in `time` or in `end` and the bound of `duration`. What `time` or `end` puts on the other point stays. So does all that these three fields do not say: that the end is not before the start, a recurrence's window for the start of its occurrence, what an entry's presence, an effect or a reference asks, and every other record. ∎

## 2. The answer is an intersection of projections

**Claim.** Let `F_0` be the set of the `h(x)` for *h* in `H`, and `F_p` the set of the `h(x)` for those *h* in `H` in which the pair *p* passes. Then `F` is the intersection of `F_0` and every `F_p`.

**Proof.** The time phase lets the world with `x` at *t* pass exactly where `H(t)` is not empty, which is that *t* is in `F_0`. The checks phase refuses it exactly where some pair fails in every history of `H(t)`. A pair does not where some history of `H(t)` has it pass, which is that *t* is in `F_p`. `travel` is the one check, and [each pair is judged on its own](../../spec/AKASHA-11/SPEC.md#checks), so the histories may differ from pair to pair. ∎

No history need pass every pair at once. A single search over all pairs would answer another question, and give too little.

**Which pairs are read.** With `x` at one instant a reference may mean one stage alone where over all of `H` it may mean several. So the pairs are all that may be of one stage in some history. Where in a history a stay is of another stage, the pair passes there, so a pair more takes nothing from `F`. A pair of stays at one place never fails, as a place contains itself, and is left out. That the constraints for passing hold in exactly the histories in which the pair passes is claim 4 of [Whereabouts](whereabouts.md#4-how-near-an-instant-is-to-a-stay), read as in its [claim on the check](whereabouts.md#7-the-travel-check).

## 3. Two answers combine

**Claim.** Let `S1 <= F1 <= S1 u U1` and `S2 <= F2 <= S2 u U2`. Let *S* be what `S1` and `S2` share, and *U* what `S1 u U1` and `S2 u U2` share, less *S*. Then *S* and *U* hold the intersection of `F1` and `F2` in the same way. The second answer may be asked for within `S1 u U1` alone.

**Proof.** What is in `S1` and in `S2` is in `F1` and in `F2`. What is in both of these is in `S1 u U1` and in `S2 u U2`, and that is `S u U`, as *S* lies in it. An instant outside `S1 u U1` is not in `F1`, so nothing need be known of it. ∎

**A pair that cannot fail is left out.** Let a search with `x` held between the least and the greatest instant of `S u U` find no history in which the pair fails. Then every history there has it pass, so `F_p` holds all of `F_0` there, and the intersection stays as it is. Only `empty` is taken for this, which is a proof by [the search](search.md#6-the-search-loses-no-choice). ∎

## 4. One component is enough

**Claim.** `PointProjection` reads the component of `x` alone, and the projection is that of the whole network where each other component has a placement, and empty where one has none.

**Proof.** Components share node 0 alone, so a placement of the network is one of each component put together ([the search](search.md#7-components-folding-and-projection)). Where another component is not known to have a placement, no instant is given as sure. ∎

## 5. One alternative gives an interval

**Claim.** Let the search settle a network with no `unknown` in it, and let some placement *q* meet its alignments and steps. Fix the distance of each aligned node, and of both ends of each step, from its origin to what it is in *q*. The places `x` has over all real placements that are left form an interval, and each is `h(x)` for a history of the constraints searched.

**Proof.** An alignment reads the distance of a node from its origin alone, and a step two such distances. These are now those of *q*, so every placement that is left meets them. What remains besides is differences and links: linear conditions over the reals, some strict. If two placements meet them, so does each between the two, as each condition holds between two points at which it holds. So the places of `x` have no gap. A choice of the constraints is met, as the network holds a settled child of it or its bounds entail one. So each placement is one of the constraints, by [the search](search.md#5-a-placement-is-found-only-where-there-is-one). ∎

The ends of the interval are the least and the greatest value of `x` by [the simplex](search.md#3-differences-and-links-are-decided-over-the-reals), each with whether it is reached. *q* need not be near to any instant asked for. It only fixes on which starts the aligned points lie.

## 6. The loop keeps the answer sound

**Claim.** Let `F_c` be a projection, held to a window. At each step of `PointProjection`, the instants found sure lie in `F_c`, and `F_c` lies in the sure ones, the undecided ones and the intervals still open.

**Proof.** At the start the window is open. Where the constraints are not linear and the window has a side without end, it is first cut to the range of `x`, which holds every `h(x)` by [the search](search.md#9-where-a-range-and-a-length-are-exact). Then one open interval at a time is searched, with `x` held in it.

- *Nothing is left.* No history has `x` there, so the interval goes.
- *An alternative with no `unknown` in it.* The cells its interval by claim 5 holds whole become sure, and they lie in `F_c`. The rest of the open interval stays open. Where it holds no cell whole, the cells it holds in part become undecided.
- *Constraints known to be met leave nothing, and an alternative with an `unknown` in it is left.* An `unknown` stands for a condition that may fail, so no instant is known to be in `F_c`. The cells of the interval become undecided.
- *No placement on the starts is built.* The interval is cut in two halves, both open. One cell, or a side without end, becomes undecided.
- *The searches are spent.* `fit_searches` ends the loop, and what is open becomes undecided.

No step takes an instant out of all three but the first, which takes one out only where it is not in `F_c`. At the end nothing is open. ∎

**The limit is named only where more work may decide more.** An answer that leaves nothing undecided is `F` itself, by the claim. So no limit that some search on the way stopped at counts, and none is named. ∎

**With differences and links alone the loop ends by itself.** Each search that finds something decides all the cells its alternative reaches, but for one held in part at each end. The alternatives are finitely many, and one search more decides each such cell. ∎

## 7. The ends of the stretches

**Claim.** The stretches are disjoint and in time order, no two of one list touch, and each end is a whole instant with whether the point can lie at it.

**Proof.** `CellSet` keeps intervals of cells with at least one cell in none between each two. Cells are numbered, twice *n* for the instant *n* and one more for the instants up to the next. A first or a last cell that is an instant gives an end that is not strict, and one that lies between two instants gives the instant beside it, strict. So a single instant taken out of a stretch leaves two stretches, each strict there. An instant is the start of one granule of the reference calendar's last unit, whose date is written. ∎

**`from` and `to`.** The window runs from the start of the first date's granule, not strict, to the end of the last one's, strict. The answer is asked for within it, so a stretch it cuts has that end. ∎

## What it rests on

| assumption | kept by |
|---|---|
| A search that says `empty` is a proof, and one that stopped does not say it | `ComponentNetwork`, `SearchOutcome` |
| An `unknown` is taken as failing where an instant is to be sure, and as met where one is to be ruled out | `PointProjection`, `ComponentNetwork` |
| The pairs read hold every pair the check reads with `x` anywhere | `TimePhase`, `StayTable` |
| A positive and a negative reading of a pair are each other's negation | `WhereaboutsReader` |
| No other check stands at the checks phase | `CanonValidator`, `TravelCheck` |

## Not proven

- That a side without end is decided. Where a placement on starts is asked for and the range of `x` has no end on a side, what is left of that side is held as `undecided`, also where the stretches go on without end there or where finitely many remain. So a `fit` is never refused as `unbounded`. The spec allows this.
- That every cell is decided. A cell an alternative holds in part stays undecided, though another alternative may hold it whole. Links of personal time can put an end between two whole instants. An interval for which no placement on the starts is built is halved down to its cells, which stay undecided.
- That the validator and a `fit` agree on every world. A `fit` reads each pair by a search. The check settles some pairs by bounds first, and there it may pass a pair the search refuses, as [Whereabouts](whereabouts.md#not-proven) says of two stays that are one instant. The answer then holds no stretch and nothing undecided for a point of an accepted world.
- How many searches an answer takes. Every pair that may fail near the answer is projected on its own.
