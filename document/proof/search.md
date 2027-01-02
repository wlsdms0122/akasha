# The search over the time network

The records of a world, and a question's proposition, are read into constraints over instants. This page takes the constraints as given and proves what the solver says of them: that it finds no history only where none meets them, that it finds one only where one does, that a truth it gives is the truth over the histories, and where a range or a length it gives is exact. That the constraints say what the rules say is the other pages of this folder.

## Notation

- A **node** is an instant to be placed. Node 0 is instant 0. A **placement** gives every node a real number, node 0 the number 0.
- An **atom** (`TimeAtom`) is one condition on a placement. A **difference** is `q - p <= c` or `q - p < c`. An **alignment** puts a node on a start of a `Granularity`, counted from an **origin**, the node of its calendar's start. A **step** puts a node where a `GranuleStep` maps another, both counted from an origin. A **link** (`DifferenceLink`) bounds the difference of two distances. `never` holds in no placement. `unknown` stands for a condition the atoms cannot state.
- A **choice** is a disjunction of a `TimeFormula` outside every other. Its sides are its **children**.
- `d(p, q)` is the bound held on how far `q` lies after `p`: a number, strict or not (`Bound`), or none. Bounds add, and a sum is strict where either is. A bound from a node to itself is **satisfiable** where it is above 0, or 0 and not strict.
- `e(p)` is the earliest place of `p`, the least it lies after node 0 by `d(p, 0)`.
- An origin is **fixed** where the bounds leave it one place after node 0, and **moves** otherwise. A calendar is fixed where its origin is.

## 1. The bounds are closed, and values of some nodes extend to all

**Claim.** `DistanceMatrix` holds between every two nodes the tightest bound any path of the differences gives. The differences have a placement exactly where every bound from a node to itself is satisfiable. Then values of some of the nodes that meet the bounds between them extend to a placement of all. Each bound is the least that can be said: it is reached where it is not strict, and come as near to as one likes where it is.

**Proof.** *Closing.* Let the bounds be closed and a tighter bound *b* from *f* to *t* be added. If the cycle of *b* and `d(t, f)` is satisfiable, a tightest path takes *b* at most once, so the new bound from *x* to *y* is the tighter of `d(x, y)` and `d(x, f) + b + d(t, y)`. Where `d(x, f) + b` is no tighter than `d(x, t)`, the second is no tighter than `d(x, t) + d(t, y)`, so no tighter than `d(x, y)`, and row *x* does not change. The same holds of a column. So the rows and columns the matrix leaves out are those that do not change. If the cycle is not satisfiable, the bound from *f* to itself becomes the cycle's, and no placement meets it. Where several bounds are added at once, a path between two of their ends runs along bounds that were closed. So closing over the paths through those ends alone, one end after another, closes all, and a cycle that is not satisfiable shows at the last of the ends on it.

*Extending.* Let the nodes `v1, ..., vk` have values that meet the bounds between them, and let *x* be another node. The bounds ask that *x* is at most `vi + d(vi, x)` and at least `vj - d(x, vj)`. By closing, `vj - vi` meets `d(vi, vj)`, which is no looser than `d(vi, x) + d(x, vj)`. So each lower end lies at or before each upper end, and strictly before it where either is strict. Finitely many such ends leave a value for *x*. Node by node this gives a placement. Starting from node 0 alone it gives one where every cycle is satisfiable.

*Reaching.* Put *q* at `c` after *p*, or a little less where the bound `c` from *p* to *q* is strict. The cycle of the two bounds between them is satisfiable, so this meets the other one too, and the two values extend. ∎

This is the minimal network of a simple temporal problem, closed as Floyd and Warshall close one, and decomposable (Dechter, Meiri and Pearl, "Temporal constraint networks", 1991), with bounds that carry strictness as difference bound matrices do (Dill, "Timing assumptions and verification of finite-state concurrent systems", 1989).

## 2. Settling loses no placement

**Claim.** `SettledNetwork` tightens the bounds by the atoms it holds. Every placement that meets the atoms meets the bounds after each step of this. So where it is left with no placement, the atoms have none. This holds wherever its rounds stop.

**Proof.** Take each way it tightens.

- *An alignment.* The node lies on a start. So it lies at or after the first start its least bound from the origin allows, and at or before the last its most allows. Where no start is admitted, nothing is left.
- *A step.* Its map `F` never moves back as its argument moves on ([Granules](granules.md#4-a-step-never-moves-back)). So `to` lies between `F` of the first and `F` of the last start left to `from`. If `F` of a start lies before the least of `to`, so does `F` of every start before it, and `from` lies on a later one. The walk over starts passes over such starts alone, so the start it stands at bounds `from` wherever the walk ends. The other side is the same.
- *A lattice.* Two starts of granules of one length, counted from origins a fixed distance apart, lie a fixed number and a multiple of that length apart. So the bound between them may be rounded down to such a distance.
- *A link.* From `l <= (to - from) - (baseTo - baseFrom) <= u`, the most of the first distance is at most the most of the second plus *u*, and the least at least the least plus *l*. The same number is `(baseFrom - from) - (baseTo - to)`, so the rule may be read of both pairs, and from either distance.
- *The linear relaxation* (claim 3) drops alignments and steps. Where it has no real placement, no placement meets the atoms.
- *Holding within a period* leaves a placement exactly where there is one, by claim 4.

An `unknown` is passed over, which tightens nothing. ∎

## 3. Differences and links are decided over the reals

**Claim.** `LinearRelaxation` says of a network's bounds and links whether a real placement meets them, and the least and the most of a distance over all that do.

**Proof.** It reads node 0, the nodes the links read and the nodes asked for. Values of these that meet the bounds between them and the links extend to every node by claim 1, as no link reads another node. So it is enough to decide linear conditions over these.

`GeneralSimplex` is the general simplex of Dutertre and de Moura ("A fast linear-arithmetic solver for DPLL(T)", 2006), with strict bounds read by an infinitesimal, `DeltaRational`. The bounds between two nodes other than node 0 are added when the values found break them. Where some of the conditions have no solution, all have none. Where a solution of some meets the rest, it is one of all. The same holds of an optimum. Where some of the bounds give no optimum, all are added before that is said. An optimum with an infinitesimal part is an end that is not reached. ∎

A network that holds no alignment and no step is its own relaxation. Settling checks the relaxation after the atoms are added, and what it tightens afterwards follows from them, so a settled one has a real placement.

## 4. Points without a bound may be held within one period

**Claim.** Let *P* be the common `Periodicity` of a network's alignments and steps: each reads two instants alike that lie a multiple of *P* apart. Take the `StrongComponents` of its bounds, with the two ends of a step, and the nodes of a link, counted as bound both ways. Drop the bounds between two components, and hold one node of each, but of node 0's, from 0 up to but not including *P*. This network has a placement exactly where the first has.

**Proof.** *From the first.* Move each component but node 0's as a whole by the multiple of *P* that brings its held node between 0 and *P*. Distances inside a component stay, and with them the bounds kept and the links. An alignment reads the distance of a node from its origin, which changes by a multiple of *P*. A step reads two such distances. Its ends are of one component, so both change by the same multiple, wherever the origin is.

*To the first.* Between two components bounds run one way alone, as two nodes bounded both ways are of one. No ring of components is bound one after another, for the same reason. So the components can be ordered such that, where `d(p, q)` is a bound between two, *q* is of the earlier one. Move each component on by a multiple of *P* that grows with its place in the order, by steps large enough to meet every such bound, and then move all back so that node 0 is at 0. What is read inside a component, and what is read modulo *P*, stays. ∎

## 5. A placement is found only where there is one

**Claim.** `ComponentNetwork` answers `found` (`SearchOutcome`) only where some placement meets every constraint, none of them by an `unknown`.

**Proof.** It answers so in four ways.

- *A placement built and checked.* `Placement` puts each node at a rational number. The answer is given where these numbers meet every atom outside the choices, every bound held in place of one, and some child of each choice. An `unknown` is met by none. How the numbers were come by does not matter.
- *A network of differences and links alone*, in a component that holds no `unknown`. It has a real placement by claim 3. Each choice is met: a child of it was settled, or was met by the bounds already.
- *The earliest places within a period.* Let a component without `unknown` hold no links, let every origin be fixed, and let some node have no bound on a side. Its network is held within a period, and `Placement` puts each node of that at a number within its bounds. The answer is given where these numbers meet the alignments and the steps too. The network then has a placement by claim 4, and each choice is met as above.
- *Branch and bound.* `RelaxationBranchAndBound` answers `found` where a real placement of the relaxation puts every aligned node on a start and every step's `to` on the image of its `from`. It meets the bounds and the links, so it extends by claim 1, and where the network was held within a period it gives a placement of the network by claim 4. This is asked of a component without `unknown`.

A component may have been projected onto the nodes its choices and its atoms but differences read (`ComponentProjection`). By claim 1 the placement extends to the nodes left out, which bounds alone read. ∎

**Branch and bound answers `empty` only where nothing is left.** Let a real placement put a node off the starts, between the latest start *s* below it and the earliest *n* above. Every placement on the starts has the node at most *s* or at least *n*. Let it put a step's `from` on a start *s* and `to` off the image. Every placement on the starts has `from` at most the start before *s*, or at *s* and `to` at its image, or `from` at least the start after. Each side bounds the distance of a node from its origin, so none of this asks that the origin is fixed. So no split loses a placement, and where every branch is left with no real one, there is none (Land and Doig, "An automatic method of solving discrete programming problems", 1960). ∎

**Branch and bound ends** where every node read is bounded, as it is once the network is held within a period (claim 4). Each branch adds bounds the placement it was split on does not meet, so none repeats the network it came from. Finitely many starts lie within the bounds. The split of an alignment leaves each side fewer starts, or fewer gaps between two starts. The split of a step leaves its outer sides fewer starts, and its middle side the step met for good. So each way down is finite, and so is the tree. ∎

**Where settling does not decide.** With differences, alignments and steps from fixed origins, a network that settles within bounds has a placement, the earliest places (claim 9). With links beside alignments or steps, or with an origin that moves, it may have none. An alignment is then a condition on the difference of two places, and the lesser of two placements, node by node, need not meet it: of the starts 0 and 5 with the origin at 0 and the node at 5, and with both at 3, it is the origin at 0 and the node at 3. So the solver asks branch and bound wherever such a network is taken to leave a history: before the search keeps one, for each end of a distance, and where a network found is held to the histories in which something more holds (`SettledNetwork.isRefutedOnStarts`).

## 6. The search loses no choice

**Claim.** Let a search of a component end without stopping at a limit. Every placement that meets the constraints agrees, on every node that is not a defined one, with a placement that lies in a network the search found. So where it found none, no placement meets the constraints. Every placement of a network found under differences alone, with no `unknown` passed over, meets the constraints.

**Proof.** *What a visit keeps.* At each visit, every placement that meets the constraints and the children branched on so far meets the bounds and some child of each open choice. This holds at the start. A child is dropped where the bounds rule out one of its atoms, or two of its differences together: by claim 1 the two leave nothing where the cycle through both and the bounds that join them is not satisfiable. A choice with one child left is met by that child alone. A choice with a child whose differences the bounds all entail is met by every placement within the bounds, so leaving it out loses nothing and lets in nothing. A choice is checked again only where a bound its check reads has changed, and the check reads nothing else. Settling loses nothing by claim 2. A branch is made for each child left, and each placement meets one of them.

*What is passed over.* Each bound carries the branches it was derived from (`DecisionLevels`), so each conflict comes with a set *D* of branches such that no placement meets the constraints and *D*. A choice whose branch is not in *D* is passed over: under another of its children *D* still stands. Where every child of a choice fails, the union of their sets, less the branch itself, with the branches that opened the choice or ruled out its other children, is such a set for the branches above. Where a network was found below, every branch is counted in the set, so none is passed over. This is conflict-directed backjumping (Prosser, "Hybrid algorithms for the constraint satisfaction problem", 1993).

*Order.* Which choice comes next, by the conflicts it took part in over the number of its children (Boussemart and others, "Boosting systematic search by weighting constraints", 2004), and which child, changes the order of visits alone.

*Definitions.* Some nodes stand for no choice of a history: a truth node of `TruthDefinitions`, and the ranks and the values of `located` of `PositionBook`. The constraint that defines them is a choice whose first child reads them alone. Every atom that reads such a node reads no other node but such nodes and node 0. The search branches on a definition only when it has to. When nothing else is open it settles the first child of every definition left, together. Where that leaves a placement, take any placement of this visit. Its defined nodes may be given the values of the settled network and its other nodes kept, as no atom ties the one to the other. So nothing is lost on the other nodes. Where it leaves none, the first definition whose first child does not go with those before it becomes an ordinary choice, and is branched on.

*What is given once.* A network found is not kept again where another found holds the same alignments, steps and links and the same bounds between the nodes that are not defined.

*What a network holds.* Without alignments, steps and links the bounds are the atoms settled, and each choice is met by a child settled or entailed. ∎

## 7. Components, folding and projection

**Claim.** `TimeNetwork` searches each component on its own, and an answer over all is `empty` where one is, and `found` where each is. Constraints added to a network are searched over the components they read alone. Definitions that nothing reads are left out. Each gives what one search of all constraints would.

**Proof.** An atom joins the nodes it reads, and a choice those any of its atoms reads, node 0 left out. That the placements are then the product of the components' is proven beside the spec on [points in world time](../../spec/AKASHA-8/proof/PROOF.md#6-the-histories-are-the-product-of-the-components).

Before joining, `ConstraintFold` takes an atom that the bounds outside every choice entail as true and one they rule out as false. Each such atom has that one value in every placement that meets the atoms outside the choices, so the placements stay the same. Where every child of a choice is so ruled out there is none, and nothing is searched. The bounds of parts that share node 0 alone add up over node 0, as a path from one to another passes it.

*What nothing reads.* `DefinitionSweep` leaves constraints out before a component is made of them, and again of what folding leaves. Call a node free where a constraint defines it and no component already made holds it. A constraint is **idle** where differences that read a free node, and otherwise free nodes and node 0 alone, make it hold: those of a definition's first child, or all of one that makes no choice. Two free nodes are of one **group** where such differences of one constraint read both. A group is left out, with its idle constraints, where the differences of all of them have a placement together, and no constraint kept reads a node of it. Constraints that are not idle are kept, and so is each group whose differences have no placement together, as ranks that go round in a ring have none.

Every placement that meets all constraints meets those kept. Now take one that meets those kept. None of them reads a node of a group left out, so the nodes of these may be given other values. Two groups share no node but node 0, so give each the values of a placement of its own differences. Each constraint left out then holds by its differences, whatever its other children read. So the placements are the same on every node that is not left out, and one is left exactly where one was before. An `unknown` in a child of what is left out counts for nothing, as the constraint holds without that child.

Whether the differences of a group have a placement is read from the shortest paths over them, which settle within as many rounds as there are nodes exactly where no cycle is below zero (Bellman, "On a routing problem", 1958). Each strict bound takes one infinitesimal off, so a cycle of 0 with a strict bound on it is below zero.

Constraints added later may read a node left out. The network keeps what it left out (`UnreadDefinitions`), and each group they read a node of, and each group read by one so taken up, is added with them and swept with them. So what is searched is always all the constraints with groups left out that nothing in it reads. What folding made of a constraint before it was left out stands, as the atoms it was folded by are in the network, or in a group left out whose nodes it no longer reads.

A component is projected onto the nodes its choices and its atoms but differences read, and those the added constraints read. By claim 1 a placement of these extends to the rest, and what is added reads none of the rest. ∎

## 8. A truth is the truth over the histories

**Claim.** Let the constraints read for a proposition hold in exactly the histories in which it is true, those for its negation in exactly those in which it is false, but for an `unknown`, which is written only as a looser condition. Then `Supervaluation` gives `true` only where no history has the proposition false, `false` only where none has it true, and `open` only where some history has each. Otherwise it gives `undecided`.

**Proof.** It searches the records' constraints twice, once with those of the proposition and once with those of the negation. `Truth` is `true` where the second search is `empty` and the first is not, and `false` the other way round. Taking an `unknown` as met leaves more placements, never fewer, so `empty` still says that there is no history, by claims 2 and 6. `open` is given where both are `found`, which by claim 5 rests on no `unknown`. Where both are `empty` the records allow no history, and neither truth is given.

*Where one search is enough.* The negation is searched first. Let that be `empty`, and let a history of the records have been `found` (`Supervaluation.isFound`). By claim 5 there is one, and as it does not have the proposition false, it has it true. So the search for the proposition would not be `empty`, and the truth is `true` whatever it gives. It is not made, and no limit it would stop at is named, as the truth is what that work done in full gives. A truth over some of the records is alike, as each history of all is one of theirs, and meets the invariants of the records left out (claim 11).

Where a search stops, `RelaxedSearch` searches again over the constraints of some of the records, a growing part around the proposition. A reading of a position that is put off for a record ([Whereabouts](whereabouts.md#3-containment-at-an-instant)) is among the constraints of that record, and in the parts the record is in alone. The search takes from the parts only that none is left, which then holds of all the records ([facts, claims and statements](../../spec/AKASHA-2/proof/PROOF.md#3-a-truth-over-some-of-the-time-constraints-is-the-truth-in-the-world)). ∎

## 9. Where a range and a length are exact

What a range and a length are is given by [the spec](../../spec/AKASHA-8/SPEC.md#ranges-lengths-and-ages): the narrowest granules and integers over the histories. Every history lies within what the solver gives, by claims 2 and 6.

**Claim.** Let no search and no rounding stop at a limit, and let the component hold no `unknown`. Then how far one node lies after another is given exactly.

**Proof.** By claim 6 the histories lie in the networks found, and the range over all is the narrowest that holds the range of each (`DistanceRange`). So take one network.

*Differences alone.* This is claim 1.

*Links alone.* This is claim 3. The integers given are the greatest no distance is below and the least none is above, strict where the optimum is no integer or is not reached.

*Alignments and steps from fixed calendars, between node 0 and another.* First let every node be bounded below. Nothing tightens any more, so the earliest place of an aligned node is a start and is not strict. For a step with map `F`, `e(to)` is at least `F(e(from))`, as a bound is carried forward, and `F(e(from))` is not outside the bounds of `to`, as it is carried back. So `e(to) = F(e(from))`, and neither is strict. Put every node at its earliest place, or after it by its rank times a small number, as the proof of [the earliest places](../../spec/AKASHA-8/proof/PROOF.md#10-the-earliest-places-of-the-points) does. That proof reads of a granule only that its start is not strict and follows from the point as shown here. So this is a placement, and each earliest place is reached, or come as near to as one likes.

Now let *U* be the nodes with no bound below. The network has a placement: held within one period by claim 4 every node is bounded, and where that leaves nothing the network is not kept. No node of *U* has a bound that holds it at or after a node outside *U*, or it would be bounded below. The two ends of a step are both in *U* or both outside, as a bound is carried both ways. So the nodes outside *U* have a placement at their earliest places. Give those of *U* their values in some placement of the network, moved back by a multiple of the period so far that they meet the bounds that hold them before nodes outside *U*. This is a placement. So the least bounds outside *U* are reached as before, and a node of *U* lies as early as one likes. The latest places are the same with the order turned round.

*The same network, between two other nodes.* The bounds may be wider here, as starts leave gaps. The end is found by holding the two nodes at least *v* apart and settling again. What is settled so has a placement, by the case before, so this says whether some history reaches *v*. A history that reaches *v* reaches every smaller number asked, so halving the integers between the two ends finds the greatest integer reached, and one more question whether some history passes it. Where one does, the next integer is the end, and it is strict.

*Links with alignments or steps, or an origin that moves.* The end is found in the same way, starting from the optimum of claim 3 where there are links, and whether a history reaches *v* is decided by branch and bound, by claim 5. The network has a placement to start from, as each found is asked for one. Where the bounds give no end on a side there is none: the strong components that lie on that side of the other node can be moved on together by any multiple of the period, as in claim 4, since no bound holds them back.

*Two components.* This is proven beside [the spec](../../spec/AKASHA-8/proof/PROOF.md#6-the-histories-are-the-product-of-the-components). ∎

**What a distance is read without.** A distance is read from a smaller network where one places the nodes read just as the whole does.

*A link that places a node.* Let `d` be the closed bounds of a network, and *v* a node that one link alone reads, once, and no alignment or step. The link puts *v* at `a + b - c - r` for the other nodes *a*, *b*, *c* it reads and some *r* from *l* to *u*, whichever of its four nodes *v* is. `LinkForm` asks for each other node *y* that `d(v, y)` is no less than *l* and the most of `(y - a) + (c - b)`, read from the bounds of either way of pairing the four, and the like for `d(y, v)` with *u*. Take a placement of the other nodes that meets the bounds between them. *v* is then asked to be at most `a + b - c - l` and each `y + d(y, v)`, and at least `a + b - c - u` and each `y - d(v, y)`. Two ends of the link leave an instant, as its range is not empty. Two ends of the bounds do by claim 1. An end of the link and one of a bound do by what was asked, where equal ends are both reached or the sum that makes them equal is not. So every lower end lies before each upper one, and there is an instant for *v*. The placements of the other nodes are thus the same without the link, and the bounds between them are kept.

`LinkElimination` leaves such a node out with its link, and goes on with the nodes left, so a chain of links goes from its last on. Nodes a fixed distance apart are read as one, as each has its place with the other. A node read brings its link back, and with it the nodes that link reads, which were left out after it or not at all. What is asked is asked of the bounds as they stand, so nothing is assumed of the constraint that made the link: a node held closer by another constraint fails it, or that bound was carried on to the nodes left, which then keep it.

*A choice that holds whatever the rest.* A choice is **idle** (`ChoiceElimination`) where the atoms of one child are of two kinds. Some follow from the bounds and links outside every choice, by the bounds or by the optimum of claim 3. The others are differences among node 0 and nodes of its own, and have a placement with the bounds between these. A node is a choice's own where no other choice left and no alignment, step or link reads it, and each bound between it and another node is the sum of those through node 0. Take a placement of the rest. Give the own nodes values that meet those differences and their bounds to node 0. They then meet every bound, the child holds, and so does the choice. So the placements of the other nodes are the same without it. Choices are left out one after another, as one left out reads nothing any more. A choice whose own node is read is kept, and then each whose own nodes it reads.

*The histories with a granule placed.* Ages are counted from the start of the granule that holds an origin. Each instant lies in one granule of a calendar, so each placement extends to its start and its end in one way, and a network with these placed has the same placements of every other node. They are placed where an age is read (`Solutions.placing`), and no other distance reads them. The instant a personal time reaches from another origin is a node of its own, placed so by one link. An age reads three nodes alone, its origins and its point. So `Solutions.read` keeps of each network the nodes these need, and by claim 1 the bounds between them say all that the rest does. Networks then equal have the same placements, and one is kept.

*Components held apart.* Histories are held to differences where one is asked of those alone in which a reference means a stage (`Solutions.holding`). A difference that holds in each history already, as the exact distance shows, asks nothing. Where each other one reads one component alone, a placement of all meets them exactly where that of each component meets its own, as the placements are the product of the components'. So the components need not be joined. Nodes no constraint reads lie anywhere, so they make a component of their own.

**More networks than are kept.** Where a search finds more networks than the limit `solutions`, the network is searched again without its idle choices. Where these too are more, a distance is read from the ones found, and then drawn outward: a search for one more placement holds the two nodes past a bound that lies at the end of what was reached, or between that and what the bounds without choices allow. A network it finds widens what was reached, by a distance some placement gives. Where there is none, nothing lies past the bound. So it ends with the exact distance, or stops with an outer bound and names the limit. Which bound is tried changes the number of searches alone. The end reached comes first, as there is often nothing past it. The ranges in the reason of a refusal are read so from the start, with no network listed: the records without one of them may leave very many, and a reason reads the ranges of a few points. ∎

## 10. What a limit does

**Claim.** Work that stops at a `ResourceLimit` never makes the solver say `empty` or `found` wrongly. So a larger limit may decide what was `undecided`, and never changes a truth that was decided.

**Proof.** A search that stops at `visits` or `solutions` has not visited every choice, and answers `stopped` where it found nothing. Rounds that stop at `tightening_rounds`, and a walk that stops at `granule_steps`, leave bounds that hold in every placement, by claim 2. Branch and bound that stops at `relaxation_branches` answers `stopped`, which refutes nothing. `empty` and `found` say something of the constraints alone, by claims 5 and 6, whatever limit the search ran under. ∎

## 11. The time phase refuses only what allows no history

**Claim.** `TimePhase` refuses a batch only where its records allow no history. The set of records it names allows none. A batch it accepts naming no limit is accepted under every larger one. Where no search stopped, each record of the set is needed: the others allow a network that is not refuted.

**Proof.** Two searches run over every record: one for all the networks it leaves, and, where that stops, one for a single network, which visits fewer choices. It refuses where either is `empty`, or where both stop and the search over some of the records is `empty`. Fewer records allow no fewer histories, so in each case there is none.

*An acceptance that names no limit.* Let it accept. Where the first search is done, it is done the same under a larger limit. Where it stops, so that no limit is named yet, the second is not `empty`. If it stops, it names its limit. Else it settled a network *N* that is not refuted. A choice it did not branch on in *N* has a child *N*'s bounds already meet, so the first search, done under a larger limit, comes to *N* under that child, and is not `empty`. Where it still stops there, the second settles *N* again.

*The branches beside the whole.* In a world with branches each constraint holds the branch it is read in, or none where it is read in no branch by itself, as an event's place in time is (`BranchedConstraint`). Those of one branch, with those of none, are a part of all the constraints. So where a search over them is `empty`, no placement meets them all, and the records are refuted. A branch so marked may be another than the one a part of the constraint is about, and the claim stands, as only that it is a part is asked. Two branches may contradict each other only over an instant or a choice they share, so where no branch is refuted alone, only the search over all of them decides.

*What it costs.* Either search may be decided at once where the other stops: that of a branch leaves out the choices of the others, which a search over all may go through again for each choice of the branch, and that over all may hold two dates that contradict each other in another branch. So they take turns (`TimePhase.mayHaveHistory`): all the constraints and those of each branch are searched under a 256th, a 64th, a 16th and a quarter of the `visits` limit, and all the constraints then under the whole of it. The limit counts the visits of one component, and so do these bounds. Let *L* be the limit and let one of *k* + 1 networks be the first decided, under the part *v* of *L*, a quarter at most. The turns before it visit at most (*k* + 1)(*v*/4 + *v*/16 + ...), less than (*k* + 1)*v*/3, and its own at most (*k* + 1)*v*. Where none is decided so, the turns visit at most (*k* + 1)*L*/3 before the last search. A turn that refutes is exact, whatever it stopped at before, so it names no limit. One that finds the records left with a history stopped at no `visits`, and names each other limit it stopped at.

The set is made by a deletion filter (Chinneck and Dravnieks, "Locating minimal infeasible constraint sets in linear programs", 1991). Let *K* be the records kept and *R* those not yet looked at, in their order, such that *K* and *R* together allow no history. While *K* alone is not refuted, some record *r* of *R* is the last with this property: *K*, *r* and what follows *r* allow none. It is found by halving, as more records allow no more histories. *K* and what follows *r* are then not refuted. The filter keeps *r* and goes on with what follows it. It ends where *K* alone is refuted, so the set allows no history. The set without *r* is a part of the records kept before *r* and those after it, which were not refuted. ∎

*What a record left out leaves behind.* Some constraints read for a record are none it makes, and `RecordTime.invariants` holds them: a position is a place that exists at its instant, or somewhere no record names. A network of some of the records holds them for the others too. Write *S* for all of them. They hold in every history, so the records allow the same histories with *S* as without, and a part of the records refuted with *S* is refuted. *S* refutes nothing alone: with every position somewhere no record names, each constraint of *S* is met, wherever the points lie. So each refusal is of the constraints of some record, and the filter never comes to an empty set. More records with *S* are still more constraints, which is all the filter asks, and the proof above stands with *S* in every network. ∎

## What it rests on

| assumption | kept by |
|---|---|
| Every node a constraint reads is numbered, and node 0 is instant 0 | `PointTable`, `CalendarFrame` |
| A step a network holds never moves back; one that may is a disjunction | `GranuleStep`, `TimeFormula`; [Granules](granules.md) |
| A `Periodicity` moves every start and every step's image onto one alike | `Periodicity`, `PeriodicityTests` |
| An atom that reads a defined node reads defined nodes and node 0 alone, and the first child of a definition reads the nodes it defines alone | `TruthDefinitions`, `PositionBook`, `DefinitionSearchTests` |
| What is left out of a network is found by each node it defines | `UnreadDefinitions`, `DefinitionSweepTests` |
| The branches a bound is derived from are carried with it | `DistanceMatrix`, `LinearRelaxation`, `ConflictLevelsTests` |
| A check of a choice names every bound it reads | `ChoiceAgenda`, `ChoiceAgendaTests` |
| The network a distance is read from is settled, so its bounds are closed | `SettledNetwork`, `LinkEliminationTests`, `ChoiceEliminationTests` |
| Nothing but its own atoms reads the start and the end of a granule placed | `History.ages`, `TimeFormReader.ageBase` |
| The simplex is exact over the rationals | `GeneralSimplex`, `Rational`, `BigInteger` |
| `unknown` is written only where it loosens a constraint | the readers, each on its own page |

## Not proven

- That rounding comes to rest. No bound on the rounds is shown, and `tightening_rounds` stops them.
- How many branches branch and bound takes. `relaxation_branches` stops it, and what is left undecided then names the limit.
- That a truth is decided where an `unknown` was read. It may be `undecided` with no limit named, though another placement would settle it.
- That a set names no move of a place it could do without by the spec. Where a lasting stay ends is read with the move that gives it, and a stay of a move left out may end anywhere. So a set allows no history, and each of its records is needed for that network, but a move that has no part in the conflict may be among them.
- That each record named in a refusal, or in the grounds of a truth, is needed where a search stopped. The records named decide it then too, but may be too many, and the limit is named.
- How long a search takes. Whether a network with granularities has a placement is NP-hard, and the choices of one component multiply.
