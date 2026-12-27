# Whereabouts

Who is where is read from stays, from what puts one place in another, and from the time a trip takes. The solver writes each of these into constraints over instants and over a few nodes of its own. This page proves that the constraints for `located`, for the `travel` check, for a `route` question and for `where` hold in exactly the histories in which the spec has them hold, and it names the forms of a time for which this is shown. What is then said of the constraints is [the search](search.md).

## Notation

- A **stay** is a `Whereabout`: a stage at a place from one node to another. It may have no first node, and then it began before every instant, or no last one, and then it goes on past every instant.
- A **mover** is a place whose place may change (`PlaceContainment`): one with a stay of its own beside the one its `within` gives, one `within` another with an `exists` effect of its own, or one `within` a place with an `exists` effect. The others lie where their `within` leads. One of these that is `within` another exists at every instant.
- A **standing** place is a mover by an `exists` effect of its own alone. It lies in the place its `within` names while it exists, by the lasting stay that gives.
- A **loose** place is `within` a place with an `exists` effect, no event puts it anywhere, and it has one stage. It lies in the place its `within` names while that one exists, and where its position puts it otherwise.
- The **tree** of a loose place *z* is *z*, and each place from which the way up `within` comes to *z* past no mover but standing ones.
- A loose place *z* is **kept out** of a place *p* that is not in its tree at an instant where the place its `within` names does not exist then and some stay of *z* there rules it out at *p* by the time a trip takes (claim 4), also where the position of *z* lies in *p*. It has one stay there for each stage of the place its `within` names. That takes a general route that takes time and bounds the trip. A route with a means bounds none, as the stay `within` gives has no means.
- A loose place *z* is **asked** where some reading of the records or of the question holds in that a place contains something, this may rest on a position, and *z* or a place in the tree of *z* is that place.
- The **climb** from a place goes up its `within` and stops at the first mover, or at the place asked for.
- A **truth node** `n` stands for a constraint `K`. The solver holds `n` false or `K`, and reads `n` true alone (`TruthDefinitions`). It is a number, false up to 0 and true above. A **grounded** node read in the constraint of another grounded node is read true and below that one.
- A place is **put in** another where links by stays or by positions lead from it to that one, whatever a trip takes (`ContainmentBasis`).
- A **position** is the number of a place, or of none, at an instant (`PositionBook`).
- `T` is the travel time of a trip. The five clauses are those that give `located`, in their order.

Stays, positions, trips and `located` are defined by [the spec on whereabouts](../../spec/AKASHA-11/SPEC.md#whereabouts-in-one-history), and what follows from them alone is proven [beside it](../../spec/AKASHA-11/proof/PROOF.md).

## 1. The ends of a lasting stay

**Claim.** In every history the nodes `StayTable` gives a lasting stay have the values of the spec: it begins and ends where the rule says, or its truth node says that it has no end. A stay with no instant is counted as none.

**Proof.** *The start.* A lasting stay is one for each stage of its place. It begins at the later of its own start *s* and the start *c* of that stage. The node is at least both and equal to one of them, which gives the later. Where an event puts the entity in a place with one stage, the event lies in that stage, so *s* alone is the start.

*The end.* By [the proof beside the spec](../../spec/AKASHA-11/proof/PROOF.md#2-a-lasting-stay-ends-at-one-instant-and-the-later-of-two-moves-ends-the-stay-of-the-earlier) a move *m* that counts ends it at the later of *s* and the start `a(m)`, and the least of these, the end of the stage and the end of the place's stage, is the end. The constraints ask two things. The end is at one of these values, of a move that counts or a stop of the stage in question, or the truth node says that there is none. And for each move that counts and each stop, there is an end and it is no later. A value that is one of finitely many and no later than each is their least. If there is any, the truth node cannot say that there is no end, and if there is none it must.

*Which moves count.* The constraints let *m* count for the stay an event *g* gives where *m* ends after *s*, or where it starts at or after *s* and *g* has a length. A move holds the instant it starts at. So where *m* starts at or after *s* and ends after *s* both say so, and where *m* starts and ends at *s* the second says so exactly where *g* began before. This is the rule. For a stay `within` gives, every other move of the stage counts, as each lies in the stage.

*None.* A stay whose place's stage ends before it, or begins after its end, has its start after its end. Each reading of a stay asks that it is of its stage, and for such a stay that is false. ∎

A place with no `within` is given a lasting stay at itself. It says that the place is in no other, which is what the spec says of it, and no trip starts or ends at it.

## 2. No places in a ring

**Claim.** The constraints allow a placement exactly where the links of the history, by stays and by the positions read, form no ring.

**Proof.** *Stays.* Let links by stays form a ring at an instant *t*. Each of these stays holds *t*, so the one that starts last starts where all the others hold. So the ring stands at the start of one of its stays. If every stay of the ring began with a stage of its place, later than its own start, each place's stage would begin after that of the place it leads from, round the ring, which cannot be. So one that starts last begins at its own start: at the end of an event, or with a stage an event starts. There the solver asks that the place does not contain the place of the stay. In a ring it does ([proof](../../spec/AKASHA-11/proof/PROOF.md#1-containment-follows-where-places-are-put-and-no-two-places-contain-each-other)), so no placement is left. A ring in which no stay has a start is a ring of `within` alone, which the shape phase refuses. Without a ring the constraint holds, as no two places contain each other.

*Positions.* At each instant at which a position is read every mover has a rank. A stay that holds the instant puts the rank of its place at most at that of the mover its climb meets, and a position puts it strictly below. A loose or a standing place that no event moves is ranked so where it and the place its `within` names both exist. That is when its stay holds the instant, said without the records that may end the stay, which a refusal may be read without. Round a ring with a position the rank would lie below itself. Without a ring, ranks are found by taking the links from the outermost place inward. A position among the places a mover holds with no other mover between is a ring as well, and is read as no place: it puts the mover in none, as a history with the position nowhere does.

*The positions given no rank.* There are two kinds. One lies in the tree of a loose place of which no node is read at that instant for the same record, or for the question. It is read as no place (claim 3). The other lies where the way up `within` leads past standing places alone and then to its end. From there each place lies where `within` puts it, so no way leads back to the one whose position it is, but where that one is on the way itself. That is the ring named above, and it is read as no place. ∎

The ranks are defined nodes: no history has them, and by [the search](search.md#6-the-search-loses-no-choice) they rule out nothing else.

## 3. Containment at an instant

**Claim.** Let a place *p* and a place *q* be read at an instant. Of the constraints of a `ContainmentReader`, those for "*p* contains *q*" hold in exactly the histories in which it does, and those for "it does not" in exactly the others.

**Proof.** The climb from *q* meets *p*, or ends, or meets a mover *m*. In the first case *p* contains *q* and in the second it does not, in every history, as no place on the way changes its place. In the third the places from *q* to *m* contain it, and *p* contains *q* exactly where `located` of *m* at *p* is `true`: a place on that way is in *m* by links alone. That is read by claim 5 at the same instant, one mover further on, through one truth node for each place, mover and side.

*A truth node loses nothing.* In a history in which `K` holds, make *n* true, and false otherwise. A grounded node says that *p* contains *q*, or that no stay of *q* rules it out at *p*. What *p* contains in a history can be derived step by step ([proof](../../spec/AKASHA-11/proof/PROOF.md#7-located-has-one-value-at-each-instant)). Give each grounded node the number of the step it first holds in, so counted that what it reads comes in an earlier one. Then `K` holds with each grounded node it needs true and below *n*. This meets each definition and everything that reads a node.

*A truth node lets nothing in.* Where *n* is true, `K` holds, and `K` may read other nodes. The nodes are of three kinds, and those of one kind read no others but where this is said.

- *By the links.* These say that a place is put in another or is not, or that it lies in it by the stays alone. Each that says "is in" and is true leads on by a stay that holds the instant, or by a position, to a node further on. By claim 2 there is no ring, so this ends, and it can only end at a climb that meets *p*. Take those that say "is not in". If *m* is put in *p*, finitely many links lead there. The node of *m* being true makes the node of the next link true, and the last link has none, as its climb meets *p*. So the node of *m* is false.
- *That `located` holds.* These are the grounded nodes. They read each other and nodes by the links. There are finitely many, and what a true one needs lies below it. Take them from the lowest up. Each says what the clauses derive from what those before it say, so by the proof beside the spec what each says holds.
- *That `located` fails.* These read each other and nodes by the links. Let *S* be what holds by `located` in the history, the least set that meets the clauses, and let some true node say that one of *S* fails. Take the one derived first in *S*. Its node says that no way the clauses have to derive it is open, and for the way it is derived this rests on a node that says of one derived before that it fails, or on what the history alone gives, which is not so. So there is none.

So no two readings of one history say the opposite, each with nodes of its own. ∎

A node may be read back to while it is defined. By the links that is a ring, which no history has. A trip reads containment at two instants, and there two readings may lean on each other. For "is in" the numbers rule it out, as each would lie below itself. For "is not in" it is right: what nothing derives is not so. The numbers are the level ranking by which a least model is written in differences (Niemelä, "Stable models and difference logic", 2008).

**A loose place** is read without a node: it and the place its `within` names exist and *p* contains that one, or the second does not exist, the position of the first is in a place *p* contains, and none of its stays rules *p* out by claim 4. That is `located` of a place whose stays last exactly while the place it is in exists.

*Where a position leads into its tree.* A position that lies in the tree of a loose place *z* is read through a truth node. Where *z* is asked, the node stands for "*p* contains *z*", or for its negation, at that instant, and is read as above. Where *z* is not asked, it stands for that and for one thing more: at that instant *z* is kept out of some place *r* that a reading, at this instant or at one that may be this one, asks not to contain the position of the same one. A reading that *r* does not contain *y* is read up the way from *y*, one mover at a time, and where it comes to rest on a position, that is the position of the last mover on the way: of *y* itself, or of what *y* goes along with. That one is whose position is asked. What is read of a history is made with "and" and "or" alone, of conditions on instants, of "*p* contains *x*" and of "*p* does not contain *x*". It has no negation over these, as each side is written on its own.

*What is read, whatever holds.* A reading that the position of *y* is not in *r* at an instant reads, over every place *y* may lie at, that *r* does not contain that one. For a mover that is not loose this is read then and there. For a loose *z* it is a node that is put off, and what is read then and there is whether *z* is kept out of *r*, where the records do not rule that out. Say then that *r* is *asked of y*. A node in the tree of *z* that is not put off any longer is read as any reading is, and may ask further places of the position of *z*. All this depends on what is read alone, and not on a history.

A reading by the links, that *y* is put in *r* or is not, asks for less. That it is asks for a loose place that is *r* or has *r* in its tree, as above. That it is not asks for none, as no trip keeps a place out of where it is put: whatever *z* is put in, what lies in *z* is put in too.

*That loses nothing.* Take a history *H* that meets the records and the side of the question that is read. In it, for each instant and each *y*, follow the position of *y* up: while it lies in the tree of a loose *z* that is not asked, and *z* is kept out in *H* of no place that is asked of *y* at that instant, go on to where *z* lies, in the parent of *z* while that exists, else at the position of *z*, and nowhere where that is nowhere. As *H* has no ring, this ends. Let *H'* have the position it ends at for every *y* and every instant, all at once, and the rest of *H*. That place exists, as something lies there.

Give each node that is read the value in *H* of what it stands for, and one put off the value true where that holds in *H* and *z* is kept out in *H* of a place asked of one whose position it reads. Each constraint read was met by *H*. It is made with "and" and "or" of conditions on instants, which are the same, of nodes, of one grounded node lying below another, and of what says that the position of *y* is in *r*, or is not: that it is one of some places, and a node, or nothing more, for each. That last kind alone has changed, and with it which nodes are read below which.

- *The position of y is not in r.* So *r* is asked of *y*. Each *z* passed on the way is kept out of no place asked of *y*, so not of *r*. As *r* does not contain the position of *y* in *H*, it does not contain *z* either, as *z* contains that one. Nor does it contain where *z* lies: else *z* would be in *r*, or there would be a ring where *r* is in the tree of *z*. So *r* does not contain the place where the position of *y* ends. If that place is in the tree of no loose place that is not asked, the node for it says so and is true. Else it is in the tree of such a *z*, and as the way ended there, *z* is kept out in *H* of a place asked of *y*. So the node for it is true as well.
- *The position of y is not put in r.* As *r* does not have the position of *y* put in it, it has none of the *z* passed on the way, nor where *z* lies. So it does not have the place where the way ends. The node for that is true as before.
- *The position of y is in r, or is put in it.* A loose *z* that has *r* in its tree is asked, so none passed on the way has it. As *r* contains *z* in *H*, or has it put in it, it does so for where *z* lies, and so for the place where the position of *y* ends. The node for that is true as in the case before. A grounded one is below the node that reads it: in *H*, that *r* contains the position of *y* is derived from its containing *z*, and that from its containing where *z* lies, so each step up the way is derived before the last.

So each constraint is met. What a trip takes is held to by the nodes it is read by, and these have the values of *H*, though two places may be nearer in *H'* than in *H*. The way up from any place in *H'* is made of steps of its way up in *H*. So there is no ring, and the ranks of *H* do. So the constraints read have a solution, and by the next paragraph a solution gives a history. ∎

The instants are those of the history: two nodes may be one instant, and there a position is one (claim 5). What is asked of *y* at the one is then asked at the other. So the node of a reading at an instant counts each *r* asked of *y* at a node that may be that instant, and reads at its own instant whether *z* is kept out of *r*. Where the two are one, that is the same as at the other. Where they are not, the node may be true though nothing is asked of *r* then, and one node stands for all whose positions are read in the tree of *z* at that instant, with what is asked of any of them. To count more as kept out is right as well (below). So the node says nothing of two instants being one, and readings that have nothing else in common stay apart in the search.

*That lets nothing in.* A node only implies what it stands for, and one that stands for more than "*p* contains *z*", or its negation, implies that one too. Where some node in the tree of *z* is read at an instant for a record, or for the question, so are the ranks of each position that one reads in that tree then, for whichever of them the node is read (`DeferredReadings`). So a solution has "*p* contains *x*" by a position in a tree only where it holds. Take the positions of the solution, but nowhere for each in the tree of a loose place *z* where no record that reads that position then, nor the question, has a true node in the tree of *z* then. Each position that is left has its ranks read, by the one that has the node. All ranks are of one book, so two links leave no ring though two records read them (claim 2). A position taken away held up no true node that says that a place contains something or that something is put in it, in any record, as it passes no true node in that tree. "*p* does not contain *x*" is true still. Where that rests on a stay that rules *x* out, it rests on a route that serves the trip, and so on true nodes that say that its ends are put in the places of the route: the positions these pass are left. What no node reads may contain more than before, as fewer routes serve a trip where less is put in their places, and nothing is said of it. So each reading is what it stands for, by the proof above.

*Which histories, and not whether one.* To move *x* out makes another history. So where it matters which histories a side has, as for the grounds of a truth that is `open`, every loose place counts as asked and no reading is put off.

*Records and questions.* The records are read first, and what they ask for themselves is read with them. Their other nodes stay open. Where the records are searched alone these are closed, each false or with the place kept out of one the records read, and a question closes them again by what it reads beside the records. In each search the readings are those of the records and of the question together, so the paragraphs above hold for it. To ask for more than is needed, or to count more as kept out, is right as well, as they hold for any set of places asked that has those in it which must be, and a node that may be true in more histories still implies what it stands for. A refusal and the grounds of a truth read some records without the others, so each record has nodes of its own. What one reading defines another may read where it is of the same record or of the question, in the same branch and in one search or those that share its readings. Between two records, two branches or two questions nothing is shared. But a node of the one side and a node of the other, for the same two places, instant and branch, are never both true in a history, whatever records they are read for. This is said of them before either is read, by one more node, which has the value of "*p* contains *z*" and which both sides read. It loses no history, and it saves a search the trying of each way in which both could hold. ∎

**What the records rule out is not read.** Whether *z* is kept out of *p* at an instant, and whether two instants may be one, is asked of the records alone, once for each. The bounds between the nodes of the records say no for most, as for two dates, and a search says it for others (`RelaxedSearch.rulesOut(_:)`). Where no history of all the records has it, it is left out of what the node says, and a node that is left with nothing is false. Every history of the records and of a question is one of the records, so nothing is lost, and what was found for one question holds for each other. The search leaves the nodes put off open, which only lets it find more, and where it stops at a limit nothing is left out. A refusal and the grounds of a truth read some records without the others, and these have more histories. So there nothing is left out in this way (`DeferredReadings.closing(isWhole:)`). ∎

**Read a layer at a time.** To read a loose place asks for others in turn, and most searches need few of them. So a question's search is made in rounds (`DeferredReadings`). The nodes of a loose place that is not asked are read last, and what keeps it out is read first. The two sides of a truth are two questions, each read by itself. Let *R* be what is read so far, with what keeps out each loose place that is not asked, for the places *R* reads not to contain something, and with the ranks of the positions in the tree of each loose place asked, or of which a node is read then for the same record or for the question.

*Claim.* Where *R*, with every node not read yet false, leaves a placement, some history meets the whole. Where *R* leaves none with the nodes not read yet open, but those of a loose place that is not asked true only where it is kept out as *R* has it, no history meets the whole. The rounds end with the answer of the whole.

*Proof.* A node only implies what it stands for. One that is false claims nothing, and one that is true was read. Where the nodes of a loose place are false, a position in its tree says nothing true, and is nowhere. So the placement gives a history as above. For the second, a history that meets the whole meets *R* with each open node true where what it stands for holds, as *R* is a part of the constraints of the whole. The paragraphs above, taken for what *R* reads, give it positions with which a node in the tree of a loose place *R* does not ask is true only where that place is kept out as *R* has it. So the nodes of these may be false elsewhere. Each round reads nodes that are not read yet. There are finitely many (below), and when none is left the two searches are that of the whole. ∎

This is abstraction refinement: one search looks at fewer histories than there are, the other at more, and each round brings the two nearer. What is refined is chosen by what is asked, and not by a history found, as in the refinement guided by counterexamples (Clarke and others, "Counterexample-guided abstraction refinement", 2000).

**A place that is gone.** Let no stay put a place in *p*, but the one `within` gives a loose or a standing place. Where a position lies in *p* at an instant, *p* exists then. Take the last link on the way up from the position to *p*. A position lies at a place that exists. A loose or a standing place is in the one its `within` names only while that exists. Any other place `within` *p* is no mover, so *p* has no `exists` effect and exists at every instant. So a reading of "a position lies in *p*" says as well that *p* exists. It says nothing new, and a search need not try each way up to find that a place torn down holds nothing. ∎

**A standing place** is read by its existence: *p* contains it exactly where it exists and *p* is the place its `within` names or contains that one. That one exists at every instant, as what is `within` a place with an `exists` effect is no standing place. So the stay `within` gives lasts exactly while the place exists, and no other stay is there. Its position and the trips to it say nothing more. It keeps its ranks, as those are laid for the stays of every mover, so claim 2 holds as before. ∎

**The reading ends.** Truth nodes are named by the two places, the side, the instant and the one left out, and those put off by the record and the branch they are read for as well. So there are finitely many, and one named again is not read again. What is read for one node goes up `within`, which has no ring, and stops at a node, or at a place no mover is above. At a loose place it goes up again, or to its position, over every place, and from there it goes on through nodes alone. ∎

**Where the climb may go on.** A standing or a loose place that surely exists at an instant, in a place that surely does, lies in that one then. So `WhereaboutsReader` climbs past it at that instant as past a place that is no mover, and reads no node for it. ∎

## 4. How near an instant is to a stay

**Claim.** Let *t* be an instant and let a stay be at *q*. Let the limit `periodic_routes` not be reached. The constraints the solver calls near hold in exactly the histories in which neither of *p* and *q* contains the other at either end of the trip and *t* is nearer to the stay than the travel time to *p*, or, where there is none, in the stay. Those for their negation hold in exactly the others, but for a period that `StageWindow` does not read, where an `unknown` stands.

**Proof.** *Inside the stay.* The time between is 0. The trip has no instant after it leaves and before it arrives, so it takes no route with a `period`. No stay is the later one, so it has no means. So *t* is too near exactly where neither place contains the other and no general route without a period that takes no time leads on the trip. These are the conditions read, both places at *t*. The one instant left out is the start of the stay, where the trip leads from *t* into the stay and may have the means of the stay. It is read below.

*Before and after it.* There is one trip on each side. After the stay it leaves at its end and arrives at *t*, with no means. Before it, it leaves at *t* and arrives at its start, and it has the means of the stay where no other stay lies between: one that is of the stage, starts at *t* or later and ends by the start.

*Which routes.* A route may be taken where it holds in the branch and an instant its period allows lies strictly between the two ends. This is the question whether a window and an open stretch share an instant. It is written for both sides, with the nodes of the window as definitions ([Granules](granules.md)). A route serves the trip where the two ends are put in its places, each read at its own instant, by claim 3. It leads on it where each of its places contains the end or lies in it. That a place lies in the end is read by the links alone, without positions, and without the links of the one who goes, as the rule on [routes](../../spec/AKASHA-11/SPEC.md#routes) says.

*The time.* A distance is too near for a route that lasts at least *l* where it is below *l*, or at *l* where the route lasts longer than *l* in every case. This is a bound, strict or not. The distance is below the least of several routes exactly where it is below each. It is below the greatest of several exactly where it is below one. So it is too near for one kind of routes where it is too near for some route of the kind that serves the trip, and for each that leads on it. No distance is too near for a route that takes no time, so one that leads on the trip makes this fail, as it should. A route whose places contain the ends in every history leads on the trip as well, and there the first is said with the second. The travel time of a trip with a means is the greater of that of its two kinds, where either exists. A distance is below the greater of two exactly where it is below one of them. So it is too near where it is too near for either kind.

*Fewer routes read.* A route is left out where a route of its kind that is faster bounds the trip in every history. It then sets no least time. Where no place on the way moves, the routes that lead on the trip are the same in each history, and the travel time is a number for each set of periodic routes it may take. ∎

## 5. `located` at an instant

**Claim.** The constraints for `{"located": {"entity": x, "place": p, "at": a}}`, *a* an anchor, hold in exactly the histories in which it is `true`, and those for its negation in exactly the others.

**Proof.** *The stage.* The reference to *x* means one stage that holds the instant, or none. For none the first clause gives `false`, and the solver has that as an alternative of the negation alone. Else each stage is an alternative, read where the reference means it.

*x is p.* The proposition holds where the stage holds the instant, by the second clause.

*The third clause.* The solver has an alternative for each stay of the stage: it is of the stage, holds the instant, and *p* contains its place then. A place's stay at itself is in no place but itself. The negation asks of each stay that one of these fails.

*The fourth and the fifth.* Where no stay puts *x* in *p*, *x* is there exactly where no stay rules it out and its position is a place *p* contains. A stay rules it out by claim 4, where no explained move of the stage lies between. For a mover a lasting stay that holds the instant rules out the position too. While it holds, the position of the place is the stay's place, so what is not read by the third clause is `false`.

*An explained move.* Its event runs from *a* to *b*. A stay is before it as a participant of the event, or where it ends by *a*, and after it where it starts from *b*. The stay the move gives is after it. The move lies between where the stay is before and the instant is at *b* or later, or the stay is after and the instant is at *a* or earlier. These are differences, so both sides are exact.

*The position.* A history has one position of a stage at an instant. The solver may read two nodes for two instants that some histories make one. `PositionBook` holds that the instants differ or the positions agree. Any value of a position is allowed that is nowhere or a place that exists at the instant, and that makes no ring by claim 2. So a placement gives a history and a history a placement. ∎

## 6. `located` over a time

**Claim.** Let *a* be a time. The constraints for `located` hold in exactly the histories in which it is `true` at some instant *a* allows. Those for its negation hold in exactly the others.

**Proof.** *It holds.* The solver places a node in the time and reads claim 5 there. Some value of the node meets this exactly where some instant does.

*It fails.* At every instant of the time that is in the stage, two things must hold. No stay puts the entity in *p*, and the position does not. A position is read at finitely many instants, and the solver asks at each of them that claim 5 fails there or that the time does not hold the instant. At every other instant a history may have the position nowhere, and then only a stay can make `located` true. So it is left that no instant of the time lies in a stay that puts the entity in *p*.

- *A stay at a place whose climb meets p.* The stay must miss the time. A `StageWindow` misses a stay where no first instant of the window at or past a bound lies in it, and there are finitely many candidates for that.
- *A stay at a place in a mover.* The mover must be in *p* at the instant as well, so the instant lies in a stay of the mover, and so on: a chain of stays. Let the stays of the chain hold the instants `[a1, b1], ..., [an, bn]`. What they share is `[a, b]`, from the latest `ai` to the earliest `bj`. Each stretch `[ai, bj]` holds it, and it is one of them. So a set of instants, whatever it is, has none in `[a, b]` exactly where it has none in some `[ai, bj]`. The solver asks this of the time and of every *i* and *j*. Where the time is one stretch it asks less: that the time misses one of the stays, or that two of the stays are apart. Stretches of a line share an instant exactly where every two of them do (Helly, "Über Mengen konvexer Körper mit gemeinschaftlichen Punkten", 1923).
- *More stages than one.* `SharedStageReader` reads the instants of the chain as one set, the stays met and joined, and asks that the window shares none with it, for each choice of stages. A set is met by the window or missed by it as a whole, so nothing is asked of the stretches of the time. ∎

A chain that comes back to a mover on it would be a ring at each of its instants, so leaving it out loses nothing, by claim 2.

## 7. The `travel` check

**Claim.** `TravelCheck` gives a reason for a pair of stays only where it fails `travel` in every history. It gives one for each such pair where no search stops at a limit, no `unknown` was read, each stay's reference is read to mean its stage alone, the greatest time between the stays is one that a history reaches or comes as near to as one likes, and the two stays are not one instant with a means in some history.

**Proof.** *One history.* The pair fails where both stays are of the stage, no explained move lies between them, and one of two things holds. One ends by the start of the other, and the end of the first is too near to the second for the trip between, by claim 4 with that end for *t*. Or neither ends by the start of the other. Then they share an instant, and at an end of one of them which both hold the rule is that of an instant inside a stay, without a means. Two stretches that share an instant share the later of their starts, so looking at the ends is enough. The places must also be apart at both ends of each trip, and that each trip reads.

*Bounds first.* The solver reads the greatest time between the stays (`StayPair`), and the least and the greatest travel time over all sets of routes the trip may take. The set each history has is among them.

- The pair *fails* where no place may contain the other, neither stay may be empty, no explained move may lie between, and the greatest time between is too near for the least travel time. Every history has no more time and no less to travel.
- The pair is *fine* where a place contains the other over both stays in every history, or where the greatest time between is not too near for the greatest travel time. In the second case a history reaches a time that is far enough, by the condition of the claim.
- Otherwise the constraints that the pair does not fail are searched, and the pair fails where they leave nothing, by [the search](search.md#8-a-truth-is-the-truth-over-the-histories). ∎

**The fields.** `gap` is the greatest time between. A travel time is the least of one route, so `needed` is one of finitely many numbers. They are asked in ascending order whether some history has the trip within that time, and the first is the least. `route` is the first id, in order, that gives it in some history. A search that stops counts as one that found, so `needed` is then no more than the least, and the limit is named. ∎

## 8. The `route` question

**Claim.** `RouteQuestionReader` lists a pair of stays only where the spec does, with the shortest recorded route time as `known`.

**Proof.** A chain is a path over places joined by routes, and Bellman and Ford's rounds give the least total over paths from any of the starts to any of the ends (Bellman, "On a routing problem", 1958). The starts are the places that contain the one end and not the other, and where some chain leads from these, also those that lie in it.

*The ends of the trip* (`TripEnd`). The trip leaves at the end of the earlier stay and arrives at the start of the later. Where one stay ends by the start of the other in every history that is the trip. Where that is not decided the trip of a history is one of two, and both are read. An end is read at its instant, and over the whole stay, which holds that instant, where the stay has no such end in some history. `WindowContainmentReader` gives the places that contain a place over a window in every history, and those that do in some. A stay holds both its ends, so it holds over a window that ends as it does. A free mover that no lasting stay holds over the window may be anywhere, and nothing is read of it. Any other is in a place by a stay alone, so it lies in what its stays that meet the window put it in, and in nothing where none does. What the stays lead to another place only by way of the one who travels goes along, and lies in nothing.

*Between two bounds.* For each of these trips the time is read once with what holds in every history alone, and once with all that may hold in some, the routes with a period among them, and for each means the trip may have. For a start, a place that contains the one end and not the other, the first reading asks that it surely contains the one and never the other, and the second that it may contain the one and does not surely contain the other. More routes, starts and ends never make the time longer nor take a chain away, so what each history has lies between. Where all are equal, it is the time in every history.

The pair is listed where the greatest time between the stays is too near for it, and the search for a history in which an explained move lies between, a stay is empty, or a place contains the other at an end of the trip leaves nothing. That search is left out where no stay of the stage is explained, no stay may be empty and neither place moves, as then no history has any of these. ∎

## 9. `where`

**Claim.** The answer of `WhereQuestion` holds each place where `located` is `true`, and each where it is `open` and a stay makes it `true` in some history, with the events of those stays, as far as claim 6 gives the negation and no search stops. What a search leaves unsettled is listed as `undecided`.

**Proof.** *The stays.* The time is placed as a mark, which adds a point no record reads. So a history with the mark is a history and an instant the time allows. A stay is asked for each place that may contain its place: those up to the first mover, and past it those a stay of the mover may lead to, and every place where the mover's position is free. No other place contains it. A place up to the first mover contains it at each instant of the stay, so one search serves these. A stay is left out before a search only where it ends before the mark or starts after it by bounds that hold in every history.

*The truths.* A history may give the time no instant, and then `located` is `false` everywhere. The marked histories leave such a history out, so the truths are read at the time itself. The solver searches for a history in which `located` fails at each of a set of places. Where there is one, no place of the set is `true`. Where there is none, the set is halved, down to one place, whose truth is read. Every place that is `true` is in a half with no such history at each step, so none is lost.

*Together.* A stay that puts the entity in a place in some history makes `located` `true` there, by the third clause. So such a place is `open` or `true`, and the second search says which. For the entity itself the second clause comes first, so no stay is given for it. ∎

## What it rests on

| assumption | kept by |
|---|---|
| A stay is read with the presence of its entry or the end of its event | `StayTable`, `EventReference` |
| The stage a reference means at an instant, and over a time | `StageMap`, `StageTimeReader`, `SharedStageReader`; [Stage picks](stage-picks.md) |
| Whether a window and a stretch share an instant, for both sides | `StageWindow`, `WindowUnion` |
| Truth nodes and ranks stand for no choice of a history | `TruthDefinitions`, `PositionBook`, `DefinitionSearchTests` |
| Every reading of one search reads the same positions | `PositionBook`, `Supervaluation` |
| Every reading that a place contains something by a position, or does not, is noted for the loose places it bears on, with whose position it is | `ContainmentReader`, `WhereaboutsReader`, `PlaceContainment` |
| What is said to have no history of the records has none, whatever is asked later | `RelaxedSearch`, `NetworkBounds`, `RelaxedSearchTests`, `ComponentProjectionTests`; no two nodes have one number (`PointTable`) |
| No reading has a negation over what contains what | each side is written on its own; `ContainmentReader`, `WhereaboutsReader` |
| What readings share is of one record or question, one branch and one scope | `DeferredReadings`, `DeferredReadingsTests` |
| No stay puts a place in one read as gone | `StayTable` |
| What keeps a loose place out, and where a route may bound that trip | `WhereaboutsReader`, `LooseKeeping`, `TravelTime`, `TravelTimeTests` |
| Every search closes the nodes of the places no reading asks for, or reads them all | `DeferredReadings`, `RecordTime`, `Supervaluation` |
| The least a route's span lasts | `TravelTime`, [Granules](granules.md#3-how-long-a-span-lasts) |
| What contains a place over a whole pair of stays, and what may | `WindowContainmentReader`, `PlaceContainment` |

## Not proven

- What the check says of two stays that are one instant, where a move with `means` gives one of them. Each then ends by the start of the other. The spec does not say which is the later, and so not whether the trip has the means. The bounds take the first in the order of the ids as the earlier, and the search asks that both orders pass. So the verdict may depend on the ids of the two events.
- That the spec and the solver agree on an explained move of no length. The stay it gives ends no later than the move starts, so by the words of the spec it is before the move as well as after it. The solver has it after the move alone.
- That a truth is decided where many loose places have lost the one their `within` names and may each be kept out at one instant. The search tries the ways in which these lie in each other, and may stop at `visits`, which is then named.
- That every `route` question the spec asks is listed. A pair is left out, and no limit is named, where a chain needs a route with a `period`, also where the trip may take that route in every history, and where a place that an event moves may or may not lie in an end of the trip.
- That a pair is reported where a reference may be read to mean another stage because a search stopped.
