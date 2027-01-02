# Grounds

The grounds of an `open` item give each thing its values over the histories of either side. This page proves which histories give a stage a position, that the values `GroundReader` lists for one are the values it has in these, and which of the things the records read an item lists. What a position is held to is [whereabouts](whereabouts.md), and what a search finds is [the search](search.md).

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

*The rules on positions.* A position has a node at each anchor a `located` statement reads, for a place that may move, also where nothing reads the position. The records then hold it to a place that exists and not to the ranks. So `givingPosition` asks as well what binds a position that is read (`WhereaboutsReader.positioning`): its place exists, it is one with the other positions of the stage at that instant, and it is ranked with the places. Every history meets these, so they lose none. They are asked for an entity that is no place too: a side may read its position in one of its cases alone, as "the cat does not know that Bob is in the inn" does in the case that he is not there. In the other, that the cat came to know nothing, no constraint of the side holds the position to a statement that he is not in the mill all day.

*What a side reads.* No reading of a position is put off for a side: those a record put off are read with the question, before anything is asked of the side (`RecordTimeReader.side`). What they read and what the question reads takes its nodes from one table, and the search of a side keeps the number of each node made before it. So a node that is asked about later is the one the readings read. A node made after it would be given the next number that is free there, which may be another's in the table. The positions that a record reads at anchors are choices of the side as those of the question are, whether it put them off or not, and the same on both sides, as both read all that the records put off. One of a loose place may be bound only where a node that reads it is true. What binds it as a value is asked with *G* (below).

*A value listed is one.* It is listed where the constraints of the side, those of *G*, and the one that the node has this number are met by a placement. The placement gives a history of *S* ([the search, 8](search.md#8-a-truth-is-the-truth-over-the-histories)) with *G*. With *G* the rules asked beside it bind the node: it is nowhere or a place that exists then, and the ranks leave no ring ([whereabouts, 2 and 5](whereabouts.md#2-no-places-in-a-ring)). The position of another place that nothing reads is in none of the constraints but that its place exists, and that history has it nowhere. So the number is the position of *s* in that history.

*A value is listed.* Let *h* be in *S*, with *G* and the position *v*. The placement of *h* has the number of *v* at the node, and meets the constraints of the side and of *G*. So the search finds one.

*Without G it is not so.* Where a lasting stay holds *t*, `located` reads the stay and not the node, and the ranks bind the node only where the position may place the stage. So the node may have any number of a place that exists, and none of them is where the stage is. The side as a whole then gives values that no history has.

*What x contains.* A position in what goes along with *x*, for a mover *x*, would be a ring, or it is *x* itself. Such a number is read as nowhere, so with it the placement in which the node is nowhere meets every constraint as well, and nowhere is listed. The number itself is not asked. ∎

## 3. Places left out unasked

Say that a side **has** *y* in *p* where `located` of *y* at *p*, read at the anchor's point in the item's branch, is `true` in each of its histories.

**Claim 1.** Let a side have *y* in *p*, *p* a loose place, and let the climb from *y* up `within` meet a mover *m* and not *p*. In no history of the side does *p* have a position in what goes along with *m*, where *G* holds of *p*.

**Proof.** *y* goes along with *m*. Where `located` of *y* at *p* is `true`, links lead from *y* to *p* ([claim (a) beside the spec](../../spec/AKASHA-11/proof/PROOF.md#1-containment-follows-where-places-are-put-and-no-two-places-contain-each-other)). Each place on the way from *y* to *m* but *m* itself is no mover, so its one link is the one to the place its `within` names. *p* is a mover and is not *m*, as the climb would have met it. So the way passes *m*, and links lead from *m* to *p*.

Let the position of *p* be a place *q* that goes along with *m*. With *G* the position is a link from *p* to *q*, and links lead from *q* to *m*. Together with those from *m* to *p* they are a ring, which no history has. ∎

**Claim 2.** A side has what these give (`GroundReader.lying`): the proposition where it is true on the side, its opposite where it is false, and each proposition a record of the branch asserts. Of these, a `located` gives itself where it is true. A `knows` gives what is known where it is true, and nothing where it is false. A `not` gives what its proposition does on the other side.

**Proof.** The side is the histories in which the proposition is true, or those in which it is false, and every history has what a statement holds and what a `learns` without `ends` or a `uses` asserts ([AKASHA-4](../../spec/AKASHA-4/SPEC.md#ways-of-knowing)). What is known is true, whoever knows it, and is read in the branch of the `knows` ([AKASHA-9](../../spec/AKASHA-9/SPEC.md#knowing-across-branches)). Where one does not know it, it may be true or not. ∎

*In which stage.* The links of claim 1 are those of each place in the stage a reference without `stage` means at the point. A `located` that names the stage of *y* may be true of another stage of it, one that is there at the same instant. So it counts only where *y* has one stage in the branch. *p* is loose and has one.

These numbers would be found by the search to have no history, so leaving them out changes no answer. It spares the search a proof over every order of the places left. Without *G* the claim is false of the node, which nothing binds then. With *G* asked beside each number no more need be known of the place the `within` of *p* names.

## 4. What is listed

**Claim.** A position is listed on both sides where *V* differs between them, and on neither where it does not. On a side where no history has *G* the list is empty.

**Proof.** By claim 2 what is compared is *V* of the one side and *V* of the other. Both are lists in one order without repetition, so they are equal exactly where the sets are. Where no history of *S* has *G*, no placement meets the constraints of *S* and of *G*, so no number is listed, nor is nowhere. ∎

## 5. Whose positions are read

**Claim.** Let a `located` be read at an anchor, for the proposition in any branch or for a record in the item's branch. The position there of what it locates and that of the place it asks about are choices of the side, for a place that may move and for an entity that is no place.

**Proof.** *What it locates.* The reading of a `located` reads the position of the entity in each stage it may mean. The choices of a side hold every one the records read in the item's branch and every one the proposition reads, put off or not (claim 2, *What a side reads*, and [claim 6](#6-what-the-records-read-in-a-branch)).

*The place it asks about.* The reading does not read its position. It leaves the place in a log, with the anchor and the branch it is read in (`ContainerLog`). Every `located` is read at one place in the code, `RecordTimeReader.proposition`, in whatever it stands: a statement, what one learns or acts on, a `not`, an `in`, or a `knows`, which may read what is known in the branches its knower comes from too. So the log holds each. `RecordTimeReader.side` then reads the position of each place in it: of those the records left there, the ones of the item's branch, and all those the proposition leaves, for itself or for its negation. What it adds binds the position in every history, so it takes none from the side.

*What is not read.* A `believes` and a `says` hold a proposition that need not be true, and no history is held to what it says. What one stops knowing is held to nothing either. So the place such a one asks about is not read for it.

*The same on both sides.* What is read does not turn on whether the side has the proposition true. So by claim 4 each such position is listed exactly where its values differ. ∎

*Why it counts as read.* No two places lie in each other. So where *p* lies in *x*, *x* is not in *p*, and the truth of `located` of *x* at *p* turns on where *p* is.

## 6. What the records read in a branch

A choice is what a history fixes: a position at an anchor, a presence at an event, whether a stage took part, an instant of coming to know or believe, a first value, a text. Let *b* be the branch of an item whose proposition reads in no other.

**Where a record is read.** A record is read in each branch it holds in. What stands in it is read there too, but for an `in`, whose proposition is read in the branch it names alone, and what a `knows`, a `uses` or the `from` of a `learns` says that one knows, which is read as well in each branch the line of the one who knows passes through, as they may have come to know it there. A `did` of one whom an event with `others` does not list also reads whether they were there in each branch the event holds in.

**Claim 1.** Of the choices the records read, the item's side holds those read in *b*, those of whether a stage took part in an event of *b*, and those of an entity whose line in *b* passes through the branch they are read in, of its coming to know or believe there. It holds no other.

**Proof.** The constraints of the records are read within one recording (`RecordTimeReader.read`). A reading gets the nodes of a choice from `ChoiceTable` or `PositionBook` alone, and both note it with its branch as they give them. So what is recorded is what the records read, each with its branch, and a node nothing asks for is not in it. `ChoiceTable.choices` keeps of these the three kinds of the claim. ∎

*In which branch.* Whether a stage took part is one choice in every branch, and what binds it, that the stage was there, is read in each branch the event holds in ([AKASHA-9](../../spec/AKASHA-9/proof/PROOF.md#8-who-took-part-in-an-event-of-several-branches-was-there-in-each)). So the side holds it as read in *b* (`ChoiceTable.choices`), whichever branch a record reads it in.

*Why these.* A history gives each branch its own positions, presences, first values and texts, so those of another say nothing of *b*. Whether a stage took part is one choice in every branch, and what one came to know in a branch it carries along its line.

**Claim 2.** For the item, a position is read in *b* at no anchor but those a `located` of the proposition or of a record read in *b* names, and a presence at no event of *b* but those a `did` names, of the proposition or of a record read in a branch the event holds in.

**Proof.** One that names its anchor or its event reads it as named. A proposition over a window names none: that someone is not at a place all day binds the position at each instant of the day, and so every one that has a node in *b* (`PositionBook`). These are the ones the table has there and those the proposition made. The table makes one in *b* for what a `located` names, and at its anchor one for each place that may move, only where a record read in *b* holds it, and one for what a `did` of an event of *b* names only where a record read in a branch of the event holds it (`ChoiceTable.read`, which goes down each proposition with the branches it is read in, as above). ∎

**What follows.** Let some records hold in another branch alone, leave out no history of what *b* has, hold no `in` that names *b*, name no event of *b* in a `did`, say nothing of the knowing or believing of one whose line passes through both, and give a fluent no value that is new. Then an `open` item of *b* has the grounds it has without them. The table has the same nodes in *b*, so the item and the other records read the same choices there, and by claim 1 these records add none. By the premise the histories of either side give *b* the same values.

*Said in one branch or in another.* A statement of a `did` of one whom an event with `others` does not list says the same in each branch the event holds in, so an `open` item has the same grounds whichever of these the statement holds in. The histories are the same, as such a `did` has one value in all of these branches ([AKASHA-9](../../spec/AKASHA-9/proof/PROOF.md#8-who-took-part-in-an-event-of-several-branches-was-there-in-each)). It is read alike in each: whether the stage took part is one choice, and whether it was there is read in every one of them. A stage without a reading in one of them is no choice of it, as it took no part.

## What it rests on

| assumption | kept by |
|---|---|
| The nodes of a lasting stay lie where it begins and ends | `StayTable`, `WhereaboutsReader`; [Whereabouts](whereabouts.md#1-the-ends-of-a-lasting-stay) |
| Every reading of a side is made, none put off, before the side is searched | `RecordTimeReader.side`, `DeferredReadings` |
| A choice's nodes are given by `ChoiceTable` and `PositionBook` alone, which note it | `ChoiceTable`, `ChoiceLog`, `PositionBook` |
| `ChoiceTable.read` counts a record as read in each branch the readers read it in | `RecordTimeReader.proposition`, `KnowledgeReader` |
| What is taken as settled holds in each history of a side | [Whereabouts, 3](whereabouts.md#3-containment-at-an-instant) |
| A search that stops, or confirms no placement, leaves the item without grounds | `HistorySide`, `TruthGrounds` |
| What goes along with a mover | `PlaceContainment` |

## Not proven

- A value may be a place that a stay as a participant is too far from: `located` is `false` there though the position names it.
- That a position at the place itself is to be written as nowhere. The spec allows it, and says that it puts the place in no other.
- That the values of the other things are right: ranges, lengths, picks, truths and instants of coming to know.
