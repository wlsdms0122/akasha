# Proofs of AKASHA-11

This page proves what [AKASHA-11](../SPEC.md) claims of every place, stay, trip and route and does not show in place: how places contain one another, how long a place stays where it was put, that who is in a hall is in its town, and which trips a route holds. It binds nothing and decides nothing. Where a sentence here is at odds with the spec, the sentence here is wrong.

## Notation

- All is read in one history and one branch. *t* is an instant. A place is read at *t* in the stage a reference to it means there.
- At *t* a **link** leads from a place *q* to another place *r* where a stay of *q* that holds *t* is at *r*, or where the position of *q* at *t* is *r*. The first is a link **by a stay**, the second **by a position**.
- A **move** *m* of a stage is an event with a `location` effect for it. It runs from `a(m)` to `b(m)`, both included, and `a(m) <= b(m)`.
- `T` is the travel time of a trip.
- The five clauses are those that give `located`, in their order.

A stay of a place at itself, as of a ship that takes part in an event on it, is no link, as it puts the place in no other.

## 1. Containment follows where places are put, and no two places contain each other

**Claim.**

- **(a)** Where *p* contains *q* at *t* and is another place, links lead from *q* to *p* at *t*.
- **(b)** Every place contains itself, and no two places contain each other.
- **(c)** Where links by stays lead from *q* to *r*, whatever contains *r* contains *q*.

Of [Event fields read here](../SPEC.md#event-fields-read-here), on what a place contains, and of [Whereabouts in one history](../SPEC.md#whereabouts-in-one-history), on places inside each other.

**Proof of (a).** The places are finitely many and the links form no ring, so each way along them ends. Take the longest that begins at *q*, and let the claim hold of places with a shorter one. `located` of *q* at *p* is `true` by the third or the fifth clause. Either gives a place *r* that *p* contains, *q* having a stay that holds *t* at *r*, or its position there. *r* is not *q*, as a stay or a position of *q* at itself puts it in no other place. So a link leads from *q* to *r*. If *r* is *p*, this is the claim. Otherwise links lead from *r* to *p*, as its longest way is shorter. ∎

**Proof of (b).** A place contains itself by definition. If two contained each other, links would lead from the one to the other and back by (a), which is a ring. ∎

**Proof of (c).** Let *p* contain *r*, and let *q* have a stay that holds *t* at *r*. The third clause gives `located` of *q* at *p*, before any clause that could make it `false`. More links are the same step again. ∎

**The rule on rings asks no more of stays than this.** Were there a ring of links by stays, any two places on it would contain each other by (c). Of links by positions it asks more, as it reads them whatever `located` gives.

**Containment need not pass on through a position.** Let *p* contain *r* and *r* contain *q*. By (a) links lead from *q* to *p*. But where the first is by a position, *p* contains *q* only if no stay of *q* rules it out. Let one route lead from a dock to a town and take 9 days. A ship and a chest are both in the midst of being moved, from day 0 to day 20, and on day 1 the chest is at the dock, in an event it takes part in. A history may have the ship in the dock as that event ends and in the town on day 3, and the chest in the ship on day 3. For the chest the dock contained the ship when the trip left, so the trip to the ship takes no time. The trip to the town takes 9 days, and two have passed. So on day 3 the town contains the ship and the ship the chest, and the town does not contain the chest.

So it is the links that order the places in part at each instant. Containment is inside that order. It is all of it where every link is by a stay, by (c), and where no place moves, by 4.

## 2. A lasting stay ends at one instant, and the later of two moves ends the stay of the earlier

Let a lasting stay of a stage start at *s*: at `b(g)` where a move *g* gives it, and at the start of the stage where `within` does. Say that a move *m* other than *g* **counts** for it where *m* runs at *s* or later, and for a stay *g* gives with `b(m) = s` only where also `a(m) = s` and `a(g) < s`.

**Claim.** The stay lasts until the least, over the moves that count, of the later of *s* and `a(m)`, or until the stage ends. Of two moves with different ends, the one that ends later counts for the stay the other gives. Of two that end at one instant at most one counts for the other's stay.

Of [Whereabouts in one history](../SPEC.md#whereabouts-in-one-history), on lasting stays.

**Proof.** A move that counts runs at *s* or later, so the first such instant is the later of *s* and `a(m)`, and there is one, as a move holds the instant it starts at. The first over finitely many moves is the least of these.

If `b(g) < b(m)`, *m* runs after *s*, so it counts. Let `b(g) = b(m) = s`. *m* counts for the stay of *g* where `a(g) < a(m) = s`, and *g* for that of *m* where `a(m) < a(g) = s`. Not both hold. ∎

So a move that began before *s* and is still running then ends the stay as it starts. A move ends no stay by having begun later in the records or by being written later.

## 3. After a move that no other overlaps or follows, a place is put only where the move put it

**Claim (a).** Two lasting stays of one stage that different records give share an instant only where a move of no length ends one of them there, or where two moves end at one instant and neither counts for the other.

**Claim (b).** Let *g* be a move and *t* an instant of the stage, after `b(g)`, or at it where *g* has a length. Let every other move of the stage end before `b(g)` or begin after *t*. Then the lasting stays that hold *t* are those *g* gives, each while its place exists.

Of [the summary](../SPEC.md#summary) and of [Whereabouts in one history](../SPEC.md#whereabouts-in-one-history): a place stays where it was put until it is moved.

**Proof of (a).** Let *m* give the one that starts later, or either where they start together. Let the other be of `within`, or of a move that ends before *m* does. *m* counts for it, so it ends no later than the later of its own start and `a(m)`. That is no later than `b(m)`, where the stay of *m* starts. So they share at most the instant `b(m)`, and only where the other starts at it, which is a stage that starts there with a move of no length, or where `a(m) = b(m)`. Either way *m* has no length. Let both moves end at one instant. If one counts for the other, the later one begins there, and has no length. If neither counts, this is the second case. ∎

**Proof of (b).** *The stays g gives.* A move that ends before `b(g)` does not count, and one that begins after *t* ends no stay before then. So they hold *t*.

*The others.* A stay of a move that begins after *t* starts after *t*. A stay of `within`, or of a move *m* that ends before `b(g)`, is one *g* counts for. So it ends no later than the later of its start and `a(g)`. The first is before `b(g)`, or for `within` no later than `a(g)`. So the stay ends no later than `a(g)` or before `b(g)`. If *t* is after `b(g)` it has ended. If *t* is `b(g)` and *g* has a length, `a(g)` is before *t*, and it has ended. ∎

So `located` of the place at *t* is what the move gives, but for its stays as a participant, which put it elsewhere for as long as they last. One event may put a place in two by two effects, and two events that end together may, a hall and the town around it, say. Then both stays go on.

## 4. Where no place moves, who is in the hall is in the town

Call a place **fixed** where no `location` effect and no participant entry is of it, it is in the world throughout, and so is each place its `within` leads up to.

**Claim.** Let *x* be an entity with no stay at itself, and let every place but *x* be fixed. Let the town *p* contain the hall *q*. In each history, `located` of *x* at *q* is `true` at *t* only where `located` of *x* at *p* is.

Of the [Note](../SPEC.md#notes) on a hall in a town.

**Lemma.** Fixed places contain each other as their `within` leads up, the same at every instant, and of two that contain one place one contains the other. A fixed place has the one stay its `within` gives, which holds throughout, or none, and then it lies in no other place. So from each place one way leads up. Whatever contains it lies on that way, by 1. ∎

So among fixed places *lies in* and *is contained by* are one. Where *x* is a place, a route to *x* leads on no trip of *x* between fixed places: *x* contains none of them, and the one that goes lies nowhere for its own trip.

**Routes.** Let a trip lead between a place *r* and *q*, and compare the trip between *r* and *p* at the same instants, with the same means and the same periods.

- *A route that leads on the trip to q leads on the one to p.* Its place that contains *q*, or lies in it, contains *p* or lies in it, by the lemma.
- *A route that serves the trip to p serves the one to q*, as what contains *p* contains *q*.
- *So `T` to q is no less than `T` to p, where p does not contain r and `T` to p is above 0.* It is the least of the general routes that lead on the trip, or that of the routes with the means, whichever is greater. Take the kind it is of. No route of that kind that leads on the trip to *p* takes no time, so one that leads on it serves it. That one serves the trip to *q*, which so has a travel time by this kind. It is the least over no more routes, so it is no less. And `T` to *q* is not 0 through one place containing the other. *q* does not contain *r*, as *p* would. If *r* contained *q*, one of *r* and *p* would contain the other by the lemma, so *r* would contain *p*, and `T` to *p* would be 0.
- *Where the two stays of a trip share an instant*, the lesser of two trips counts, both without a means. If one of them to *q* took no time by some route, so would the like one to *p*.

**Proof.** Let `located` of *x* at *p* be `false`. It is to be shown that it is `false` at *q*. If *x* does not exist at *t*, it is. *x* is not *p*, and it is not *q*, as *p* contains *q*.

*The third clause does not give `true` at q.* A stay that holds *t* at a place *q* contains is at a place *p* contains, and `located` at *p* would be `true`.

*If the fourth clause gives `false` at p, it does at q.* Let it be by a stay at *r*. *p* does not contain *r*, so *q* does not. The explained moves between the stay and *t* are the same.

- *t* is nearer to the stay than `T` to *p*. That is above 0. If the stay does not hold *t*, `T` to *q* is no less, and *t* is nearer than it too. If the stay holds *t*, it is enough that `T` to *q* is above 0, and it is.
- There is no `T` to *p*, and the stay holds *t*. If there is none to *q*, the clause applies there alike. If there is one, it is above 0: a route of no time that leads on the trip to *q* leads on the one to *p* and gives it a travel time, and no place contains the other, as before. So *t*, in the stay, is nearer than it.

*Otherwise the fifth clause gives `false` at p.* The position of *x* is in no place *p* contains, so in none *q* contains. ∎

So among fixed places, and for one entity among them, containment passes on: what is in the hall is in the town and in all that is around it. The same is not so of places that move, by the chest in 1.

## 5. A general route holds a trip whatever lies between

**Claim (a).** Let a stage have stays one after another, each starting no earlier than the one before ends. The travel time of the trip from the first to the last by the general routes is the same whatever stays lie between, and however little each step between takes. A route with a means holds the trip only where no stay lies between.

**Claim (b).** So travel times need not obey the triangle inequality, and where they do not, the direct route counts.

**Claim (c).** Let a trip have no means, let neither of its ends contain the other as it leaves or as it arrives, let a general route serve it, and let no place of a route that leads on it contain both its ends. Then the shortest recorded route time is no more than the travel time.

Of [Routes](../SPEC.md#routes).

**Proof of (a).** The travel time is read from the routes, the two places and the two instants of the trip, and from its means. A stay between is read for the means alone, which the trip then does not have. ∎

**Proof of (b).** Let general routes from *a* to *b* and from *b* to *c* take one hour each and one from *a* to *c* ten. One who is at *a*, two hours later at *b* and two hours later at *c* passes each step and is refused for *a* and *c*. Without the third route nothing holds *a* to *c*, and it is accepted. ∎

**Proof of (c).** The route that serves the trip is a chain of one, as neither of its places contains both ends. So there is a chain, and a chain may then begin at a place that lies in the first end and end at one that lies in the last. So each route that leads on the trip is a chain of one. As neither end contains the other, the travel time is read from these routes. The shortest time is the least over all chains, and the travel time the least over these. ∎

Where one end comes to contain the other the travel time is 0, whatever the routes say. Let a ship lie at sea until an explained move puts it in the town on day 2, let one be aboard on day 1 and in the town on day 4, and let the route from the sea to the town take nine days. The ship is in the town as the trip arrives, so the trip takes no time, and the shortest recorded time is nine days.

So in an accepted world the route question is asked of a pair whose trip has no means only where in some history no route serves the trip, or a place of one that leads on it contains both ends. A pair with an end that contains the other in some history is not asked about. Otherwise some history has the two stays no closer than the travel time, and so no closer than the shortest recorded time.

**The shortest recorded route time obeys the triangle inequality** where no place contains another and no route has a period: a chain from *p* to *q* ends at *q*, where one from *q* to *r* begins, and the two are one chain from *p* to *r*. Where places contain others it need not. Let a town have two halls, let a route of one hour lead from *a* to the first and one of one hour from the second to *c*, and let routes of five hours lead from *a* to the town itself and from the town to *c*. The shortest time is one hour to the town and one hour from it, and from *a* to *c* it is ten. No record says what crossing the town takes.

## 6. When a stage is surely put in two places at once

**Claim.** Let two stays of one stage share an instant in every history of an accepted world. Then in some history one of the two places contains the other as the trip between them leaves or arrives, or an explained move of the stage lies between the stays, or the trip between them takes no time.

Of [Checks](../SPEC.md#checks).

**Proof.** Otherwise in every history neither place contains the other, no explained move lies between, and the time between the two, which is 0, is less than the travel time, or there is none. Then the pair fails `travel` in every history, and the world is refused. ∎

Each way out is met. One who takes part in a storm that carries her from one place to another is, at the storm's end, in both: she took part until then, and there the move puts her. One who takes part in two events at two places at once may do so where a door that takes no time joins them.

The claim is of one pair, and of every history. A pair that shares an instant in some histories and not in others is accepted, and in the first of these the stage is in both places. Let one take part in an undated event at *a*, and on day 5 in one at *b*, with no route between. That she is at *a* as the second starts is `open`, and a statement of it is refused.

## What it rests on

- What a place contains, routes, trips and travel times: [Event fields read here](../SPEC.md#event-fields-read-here), [Routes](../SPEC.md#routes).
- Stays, lasting stays, explained moves, positions, the clauses of `located` and that links form no ring: [Whereabouts in one history](../SPEC.md#whereabouts-in-one-history).
- That a pair is refused only where it fails in every history: [Checks](../SPEC.md#checks).
- Stages, and the stage a reference means at an instant: [AKASHA-8](../../AKASHA-8/SPEC.md#references-to-an-entity).

## Not proven

- That containment passes on through every place. It does not, where a place moves (1).
- That the clauses leave `located` one value at each instant once positions are fixed. Where two places have each been in the other, at two instants, the travel time that `located` of the one reads may rest on `located` of the other and back, and more than one set of values fits the clauses. 1 holds of each such set.
- That stays which each fit in pairs fit together in one history. The spec says that they need not ([Notes](../SPEC.md#notes)).
- That the travel time is the least time in which one could go. It is what the author's routes give, and a quicker way over several of them does not lower it (5).
