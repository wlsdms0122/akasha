# Grounds

The grounds of an `open` item give each thing its values over the histories of either side. This page proves which histories give a stage a position, and that the values `GroundReader` lists for one are the values it has in these. What a position is held to is [whereabouts](whereabouts.md), and what a search finds is [the search](search.md).

## Notation

- A **side** *S* is the set of the histories the records allow in which the proposition is `true`, or of those in which it is `false`.
- *s* is a stage of an entity *x*, and *t* the instant a history gives the anchor's point.
- *H(s, t)* says that *s* holds *t*: *t* is not before its start nor after its stop.
- *L(s, t)* says that a lasting stay of *s* holds *t*.
- **Given** is *G(s, t) = H(s, t) and not L(s, t)*: *s* has a position at *t*, and its stays do not decide it.
- The **values** of the position over *S* are *V(S) = { the position of s at t in h : h in S, G(s, t) in h }*, where a position at *x* itself is written as nowhere. It is empty where no history of *S* has *G*.
- The **node** of the position is the number the solver has for it, that of a place from 1 on, or one that is no place's.
- What **goes along** with a mover *m* is *m* and each place whose climb up `within` meets *m* before any other mover.

Stays, positions and `located` are defined by [the spec on whereabouts](../../spec/AKASHA-11/SPEC.md#whereabouts-in-one-history), and the grounds by [the spec on questions](../../spec/AKASHA-6/SPEC.md#grounds): a position is where the stage is at the anchor's point, over the histories in which the stage holds that point and no lasting stay of it does, and an empty list where there is no such history.

## 1. Which histories give a position

**Claim.** The histories in which *s* has a position at *t* that its stays do not decide are those in which *G(s, t)* holds.

**Proof.** *A stage that does not hold t.* A history gives a stage a position at each instant it holds, and at no other. So there is none to list, though no stay decides one either: such a history gives no value, as one in which a stay decides it gives none.

*A lasting stay.* While one holds, the position of the place is the place of the stay, by the spec. So the stay decides it. The lasting stays are those a `within` or a `location` effect gives a place, each only while the place it is at exists. Between them a place is where its position puts it. An entity that is no place has none, and for it *G* is *H*.

*A stay as a participant.* It gives no position. It decides `located` at some places: `true` at those that contain its place, and `false` at those too far to reach. At a place inside its own it decides nothing, as there the travel time is 0, and `located` is read from the position. Nor does it move a place. So a history has a position there as anywhere, and it is not decided. ∎

*Example.* The yard and the gate are `within` a city that ends at no recorded time. Where the city stands they are in it. Where the gate has a position, the city is gone, so the position is not the city.

## 2. The values read

**Claim.** Let no search stop. For a position read at an anchor, `GroundReader` lists *V(S)*, and no other value.

**Proof.** *The constraints of G.* `RecordTimeReader.givingPosition` asks that the stage holds the node of the point, and of each lasting stay of the stage that it is not of the stage, has no instant, or does not hold the node. The nodes of a stay have the values of the spec ([whereabouts, 1](whereabouts.md#1-the-ends-of-a-lasting-stay)). A placement of the records gives each a value, so these constraints hold in exactly the histories in which *G* does. A stage is read in the branch the position is read in, and so are its stays.

*The rules on positions.* A position has a node at each anchor a `located` statement reads, for a place that may move, also where nothing reads the position. The records then hold it to a place that exists and not to the ranks. So `givingPosition` asks as well what binds a position that is read (`WhereaboutsReader.positioning`): its place exists, it is one with the other positions of the stage at that instant, and it is ranked with the places. Every history meets these, so they lose none.

*What a side reads.* No reading of a position is put off for a side: those a record put off are read with the question, before anything is asked of the side (`RecordTimeReader.side`). What they read and what the question reads takes its nodes from one table, and the search of a side keeps the number of each node made before it. So a node that is asked about later is the one the readings read. A node made after it would be given the next number that is free there, which may be another's in the table. The positions that a record reads at anchors are choices of the side as those of the question are, whether it put them off or not, and the same on both sides, as both read all that the records put off. One of a loose place may be bound only where a node that reads it is true. What binds it as a value is asked with *G* (below).

*A value listed is one.* It is listed where the constraints of the side, those of *G*, and the one that the node has this number are met by a placement. The placement gives a history of *S* ([the search, 8](search.md#8-a-truth-is-the-truth-over-the-histories)) with *G*. With *G* the rules asked beside it bind the node: it is nowhere or a place that exists then, and the ranks leave no ring ([whereabouts, 2 and 5](whereabouts.md#2-no-places-in-a-ring)). The position of another place that nothing reads is in none of the constraints but that its place exists, and that history has it nowhere. So the number is the position of *s* in that history.

*A value is listed.* Let *h* be in *S*, with *G* and the position *v*. The placement of *h* has the number of *v* at the node, and meets the constraints of the side and of *G*. So the search finds one.

*Without G it is not so.* Where a lasting stay holds *t*, `located` reads the stay and not the node, and the ranks bind the node only where the position may place the stage. So the node may have any number of a place that exists, and none of them is where the stage is. The side as a whole then gives values that no history has.

*What x contains.* A position in what goes along with *x*, for a mover *x*, would be a ring, or it is *x* itself. Such a number is read as nowhere, so with it the placement in which the node is nowhere meets every constraint as well, and nowhere is listed. The number itself is not asked. ∎

## 3. Places left out unasked

**Claim.** Let the proposition be `located` of *y* at *p*, *p* a loose place, and let the climb from *y* up `within` meet a mover *m* and not *p*. In no history of the side in which *y* is in *p* does *p* have a position in what goes along with *m*, where *G* holds of *p*.

**Proof.** *y* goes along with *m*. Where `located` of *y* at *p* is `true`, links lead from *y* to *p* ([claim (a) beside the spec](../../spec/AKASHA-11/proof/PROOF.md#1-containment-follows-where-places-are-put-and-no-two-places-contain-each-other)). Each place on the way from *y* to *m* but *m* itself is no mover, so its one link is the one to the place its `within` names. *p* is a mover and is not *m*, as the climb would have met it. So the way passes *m*, and links lead from *m* to *p*.

Let the position of *p* be a place *q* that goes along with *m*. With *G* the position is a link from *p* to *q*, and links lead from *q* to *m*. Together with those from *m* to *p* they are a ring, which no history has. ∎

These numbers would be found by the search to have no history, so leaving them out changes no answer. It spares the search a proof over every order of the places left. Without *G* the claim is false of the node, which nothing binds then. With *G* asked beside each number no more need be known of the place the `within` of *p* names.

## 4. What is listed

**Claim.** A position is listed on both sides where *V* differs between them, and on neither where it does not. On a side where no history has *G* the list is empty.

**Proof.** By claim 2 what is compared is *V* of the one side and *V* of the other. Both are lists in one order without repetition, so they are equal exactly where the sets are. Where no history of *S* has *G*, no placement meets the constraints of *S* and of *G*, so no number is listed, nor is nowhere. ∎

## 5. Whose positions are read

**Claim.** Let a `located` be read at an anchor, for the proposition in any branch or for a record in the item's branch. The position there of what it locates and that of the place it asks about are choices of the side, for a place that may move and for an entity that is no place.

**Proof.** *What it locates.* The reading of a `located` reads the position of the entity in each stage it may mean. The choices of a side hold every one the records or the proposition read, put off or not (claim 2, *What a side reads*).

*The place it asks about.* The reading does not read its position. It leaves the place in a log, with the anchor and the branch it is read in (`ContainerLog`). Every `located` is read at one place in the code, `RecordTimeReader.proposition`, in whatever it stands: a statement, what one learns or acts on, a `not`, an `in`, or a `knows`, which may read what is known in the branches its knower comes from too. So the log holds each. `RecordTimeReader.side` then reads the position of each place in it: of those the records left there, the ones of the item's branch, and all those the proposition leaves, for itself or for its negation. What it adds binds the position in every history, so it takes none from the side.

*What is not read.* A `believes` and a `says` hold a proposition that need not be true, and no history is held to what it says. What one stops knowing is held to nothing either. So the place such a one asks about is not read for it.

*The same on both sides.* What is read does not turn on whether the side has the proposition true. So by claim 4 each such position is listed exactly where its values differ. ∎

*Why it counts as read.* No two places lie in each other. So where *p* lies in *x*, *x* is not in *p*, and the truth of `located` of *x* at *p* turns on where *p* is.

## What it rests on

| assumption | kept by |
|---|---|
| The nodes of a lasting stay lie where it begins and ends | `StayTable`, `WhereaboutsReader`; [Whereabouts](whereabouts.md#1-the-ends-of-a-lasting-stay) |
| Every reading of a side is made, none put off, before the side is searched | `RecordTimeReader.side`, `DeferredReadings` |
| What is taken as settled holds in each history of a side | [Whereabouts, 3](whereabouts.md#3-containment-at-an-instant) |
| A search that stops, or confirms no placement, leaves the item without grounds | `HistorySide`, `TruthGrounds` |
| What goes along with a mover | `PlaceContainment` |

## Not proven

- A value may be a place that a stay as a participant is too far from: `located` is `false` there though the position names it.
- That a position at the place itself is to be written as nowhere. The spec allows it, and says that it puts the place in no other.
- That the values of the other things are right: ranges, lengths, picks, truths and instants of coming to know.
