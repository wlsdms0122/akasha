# AKASHA-11: Whereabouts

Status: draft

## Summary

Who is where follows from the records the same way dates do. An entity is at an event's place while taking part in it, and at the place an event's `location` effect puts it at its end. A place is an entity like any other, so it is somewhere at each instant: it stays where it was put until a record moves it or that place ends, and what is in it goes with it. Routes give the least time anyone can take between two places, or the least by a named means, and a batch that has an entity at two places closer in time than the routes allow is refused, unless a record says how it got across. A record that is missing is not evidence that something did not happen, so whereabouts are open where no record decides them: the histories differ in where an entity was between the records that place it. They are false only where the records rule them out, as when the entity was too far away to be there. Two stays closer in time than every chain of recorded routes takes, where no route rules them out and no record says how the entity got across, are accepted and listed as an open question.

## Motivation

Whereabouts have the same shape as knowledge ([AKASHA-4](../AKASHA-4/SPEC.md#motivation)). A character is somewhere at every moment, but the records place them only at events. Between events the records leave them unplaced, and Akasha can say they were not somewhere only when getting there was impossible.

A place can be moved as well. A ship people sail in, a tree that walks with a village in its hollow, a city ceded to another kingdom: each is a place others are in, and where it lies changes. With `within` fixed for all time, a sailor in the cabin was in the home harbour wherever the ship went. A place is an entity, so it is somewhere at each instant, and what contains it is where it is then. Space changes only by a record, so a place stays where it was put until a record moves it, and what is in it goes with it.

Impossible means impossible by the records, not by any physics. A world may have portals, spells or storms that carry people off, and Akasha holds no model of what its world allows. Routes say how fast anyone can go between two places; a record that says how someone got somewhere else says the rest.

## Rules

### Event fields read here

The forms of these fields are [AKASHA-5](../AKASHA-5/SPEC.md)'s. What each means:

| field | meaning |
|---|---|
| `place` | where the event happens |
| `participants` | those present at the event, each entry a stage of its entity ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)) there over the entry's presence, the whole event unless its `from` or `to` says otherwise ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)). An entry's `place`, where given, is where that participant is when it differs from the event's place |
| `location` effect | the entity is at the place at the end of the event, and a place stays there until it is moved (Whereabouts in one history); `way`, where given, says how it got there; `means`, where given, names the means it came by |

A place entity's `within` names the place that holds it until an event moves it. A place is an entity, so it is somewhere at each instant it holds, and in one history a place *p* **contains** a place *q* at an instant *t* when *p* is *q*, or `{"located": {"entity": q, "place": p, "at": t}}` is `true` there (Whereabouts in one history): a place contains itself, the places that are in it at that instant, and so on down, but where a stay of one of them rules it out ([proof/PROOF.md](proof/PROOF.md#1-containment-follows-where-places-are-put-and-no-two-places-contain-each-other)). A `within` that forms a cycle between places refuses at the shape phase of [AKASHA-1](../AKASHA-1/SPEC.md).

An event's `place`, the `place` of an entry of its `participants` and the `place` of a `location` effect are references to the place ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)), like any reference to an entity: the stage of the place a reference means holds the event, for the `place` of a participant entry the entry's presence, and for that of a `location` effect the end of the event. Each of these is a time constraint. A place exists by its own stages alone, as any entity does, whatever becomes of the places around it, so a place with no `exists` effect of its own is in world time throughout and holds every event.

### Routes

A record of type `route` gives the least time anyone can take between two places, or, with `means`, the least time by that means:

| field | value |
|---|---|
| `type` | `"route"` |
| `id` | the record's id |
| `a`, `b` | place ids |
| `travel` | a span ([AKASHA-3](../AKASHA-3/SPEC.md)); the least time is the least the span lasts |
| `means` | optional string: the means of travel this route is for, such as `"carriage"`. A route without it is a **general** route |
| `period` | optional time ([AKASHA-8](../AKASHA-8/SPEC.md)): the route can be taken only at the instants it allows, such as `[{"after": "ev_gate_opened"}, {"before": "ev_empire_falls"}]` or, for a path across the flats, `[{"part": "spring_tide"}, {"part": "evening"}]` |
| `branches` | optional array of branch ids: the branches the route holds in, every branch without it ([AKASHA-9](../AKASHA-9/SPEC.md#what-holds-in-a-branch)) |

A **trip** from one stay (below) to a later one of the same stage leaves at the end of the first and arrives by the start of the second. In a history, its **means** is the `means` of the `location` effect that gives the later stay, where there is one and no other stay of the stage lies between the two there; otherwise it has none. A stay lies **between** two others when it starts no earlier than the end of the earlier and ends no later than the start of the later. Where neither of two stays ends by the start of the other, neither is the later one: the trip between them is then either of the two that leave at the end of one and arrive at the start of the other, without a means, and the lesser travel time of the two counts. An instant that a stay holds is compared with that stay at the instant itself: the trip leaves and arrives there, and has no means, but at the start of the stay, where it is the trip to it. In a history, a trip may take a route unless no instant the route's `period` allows lies there after the trip leaves and before it arrives. A route **serves** a trip between two places when the trip may take it and one of the two is put in the one of the route's places and the other in the other. A place is **put in** another at an instant when it is that place, or when links lead from it to that place: each place to the one a stay of it that holds the instant is at, or its position puts it in (Whereabouts in one history). It **leads** on the trip when the trip may take it and one of its places contains the one or lies in it, and the other contains the other or lies in it: whoever reaches a hall reaches the town it is in, and whoever leaves the hall for another town leaves its own. A route's place **lies in** another at an instant when the records lead from it to the other, each place to the one its `within` or a stay of it that holds the instant puts it in; a position no record gives (below) counts for nothing here, nor does a link of the one that goes: it lies nowhere for the trip, and what the records lead to another place only by way of it goes along and lies nowhere either. Containment on a trip is read where the trip is: the place it leaves at the instant it leaves, and the place it arrives at at the instant it arrives. What lies in either is read at the same instants. The routes of one kind, the general ones or those with one means, **give** a trip a time: 0 where one of them that leads on it takes no time; otherwise, where one of them that takes time serves it, the least `travel` of those that lead on it, or the most of those that serve it where that is less; and otherwise none. The **travel time** of a trip without a means is what the general routes give it. For a trip with a means, it is the greater of that and what the routes with that means give it, or the one of the two that there is. A route that serves a trip leads on it, but where a stay of a place rules `located` out where its position puts it (below): there it bounds the trip as things are put, and makes it no shorter than the routes that lead on it do. A route that leads on a trip and does not serve it bounds nothing alone, as the town may reach nearer than its hall, but a door to the hall that takes no time leaves no time to the town. The travel time is 0, whatever the routes give, when one place contains the other, at the instant the trip leaves or the instant it arrives. Where the routes give none there is no travel time, and only being in both at once is ruled out (Checks). A general route bounds every way between its places, so a trip that passes through other places is held to it as well, whatever its legs take ([proof/PROOF.md](proof/PROOF.md#5-a-general-route-holds-a-trip-whatever-lies-between)).

The **shortest recorded route time** of a trip between two places *p* and *q* is the least total `travel` over chains of routes the trip may take, general routes for a trip without a means and routes with its means for one with, each joined to the next at the same place, that start at a place containing *p* but not *q* and end at a place containing *q* but not *p*; where there is one, a chain may start at a place that lies in *p* and end at one that lies in *q* as well. It is what the recorded routes take, not a bound: a route no record gives may be shorter. With no such chain there is no shortest recorded route time.

### Whereabouts in one history

A stage of an entity ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)) is **present** at a place over an interval when an entry of an event's `participants` that means it is at that place (the entry's own `place`, or else the event's), over the entry's presence ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)), or at the end of an event with a `location` effect for it at that place, at that instant alone, or longer for a place (below). A **stay** is one such interval, and is the stage's: its being there by one entry of one event, or by one event's `location` effect. A stage of a place stays where it was put until it is moved. The stay a `location` effect for it gives lasts from the end of its event, and its `within`, where it has one, gives it a stay at that place from the start of the stage. Each lasts until the first instant, from its own start on, at which another event with a `location` effect for that stage runs, or else the end of the stage. For the stay an event gives, another event that ends at the very instant the stay starts counts only where it begins there too and the first began before: it follows the first, where of two that end at one instant otherwise neither does, and both stays last. A lasting stay holds only while the place it is at exists: it is one stay for each stage of that place that shares an instant with it, over the instants the two share. These are the **lasting** stays. While one holds, the place's position is the stay's place: it lies in that place, and in no place inside it but where another stay puts it. A place with no `within` lies in no other place, its stays as a participant aside, before the first event with a `location` effect for it begins. Where no lasting stay holds from then on, and where none holds for a place with a `within`, as while the event that moves it runs or while the place it was put in does not exist, a place is where its position puts it, as any entity between its stays. Its stays as a participant are stays as for any entity and do not move it. Stays are compared only within one stage: two stages of one entity may be at two places at one instant, and their stays never need travel between them. The **time between** two stays is 0 where they share an instant, and otherwise the length from the end of the earlier to the start of the later.

A `location` effect with `way` is an **explained move**: the record says how the entity got to the place, in the author's words. A stay is **before** an explained move of a stage when it is that stage's stay as a participant of the move's own event, or ends no later than the move starts; it is **after** when it is the stay the move's effect gives, or starts no earlier than the move ends. In a history the move lies **between** two stays when one is before it and the other after: the move is then how the entity got across, and the check below does not hold the two to the routes there. Stays on the same side are compared as usual, so walking on from where the move left the entity is held to the routes. The move lies **between** a stay and an instant when the stay is before it and the instant is no earlier than the move's end, or the stay is after it and the instant is no later than the move's start: where the stage was before the move bounds nothing after it, and where it is after the move bounds nothing before it.

A history gives each stage of an entity, at each instant it holds, a **position** ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): a place of the world that exists at that instant, or somewhere no record names. Nothing is inside a place that is not there. Only the last clause below reads it, where the stays leave `located` undecided.

In one history, `{"located": {"entity": x, "place": p, "at": a}}` at an instant *t* is

- `false` when the reference to *x* means no stage at *t*: *x* does not exist there;
- otherwise `true` when *x* is *p*: a place that exists is at itself;
- otherwise `true` when the stage it means has a stay that holds *t* at a place *p* contains at *t*;
- otherwise `false` when that stage has a stay at a place *q* other than *x* that *p* does not contain at *t*, no explained move of that stage lies between that stay and *t*, and *t* is nearer to that stay than the travel time of the trip between that stay and *p* at *t*, or, where there is no travel time, *t* is an instant of that stay;
- otherwise `true` when that stage's position at *t* is a place *p* contains at *t*, and `false` when it is not.

No place is in another on the ground of that alone. Whether *p* contains one place may rest on whether it contains another, as the travel time does, at *t* or at the other end of a trip, and that in turn on the first. Of the values that meet the clauses, `located` has those in which the fewest places contain another. There is one such set, and it is in every other ([proof/PROOF.md](proof/PROOF.md#7-located-has-one-value-at-each-instant)). A chest left a ship five hours ago, while the ship was not in the harbour, and the way from the one to the other takes fourteen: it is not in the harbour now for the ship's being there, where the ship is there only as it lies in the chest.

A history leaves no place inside a place it contains. At an instant, each stay of a place that holds that instant puts the place in the stay's place, and its position puts it in the place the position is; where such links lead from a place, through other places, back to it, the records allow no such history. The links are read on their own, whatever `located` gives: a ring is ruled out even where a stay of one of its places makes `located` false for the place its position puts it in. A stay of a place at itself, as of a ship that takes part in an event on it, or a position there, puts it in no other place.

Where *a* is an anchor, *t* is its point. Where *a* is a time, the proposition takes its value from the instants the time allows, as [AKASHA-8](../AKASHA-8/SPEC.md) gives.

### Checks

The checks phase of [AKASHA-1](../AKASHA-1/SPEC.md) refuses a batch when a stage of an entity has a pair of stays that fails `travel` in every history the records allow. Each pair is judged on its own:

- `travel`: a pair of stays of one stage fails when they are at places neither of which contains the other, at the instant the trip between them leaves or the instant it arrives, no explained move of that stage lies between them, and the time between them is less than the travel time of the trip between them, or, where there is no travel time, is 0;

A reason of a refusal at the checks phase names the check in `check` and has these fields beside it:

| check | field | value |
|---|---|---|
| `travel` | `entity` | the entity |
| | `stays` | the ids of the records that give the two stays, in ascending code point order: an event, or for a lasting stay a place's `within` gives, the place |
| | `gap` | the most time between the two stays the histories allow, a bound ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)) |
| | `needed` | the least travel time the trip may have, in granules of the reference calendar's last unit, or 0 where there is none, as where no trip joins the two: none leaves a stay without end, and none arrives at one without start |
| | `route` | the least id of the routes that give that travel time, or `null` where there is none |

### Open questions

Akasha lists, among what the records leave open:

- each entity with two stays of one stage at places *p* and *q*, neither containing the other, in every history, at the instant the trip between them leaves or the instant it arrives, with no explained move of that stage between them in any history, between which there is a shortest recorded route time, with less time between the two stays in every history than that time: "by what route did *x* get between *p* and *q*?".

The list is derived from the records, and [AKASHA-6](../AKASHA-6/SPEC.md#open-questions) writes it. An entry is emptied by a route that takes the trip in the time there was, or by moving the stays far enough apart.

## Interactions

Truth across histories, claims and statements are [AKASHA-2](../AKASHA-2/SPEC.md), whose `located` this spec gives meaning in one history. Each check run in each branch is [AKASHA-9](../AKASHA-9/SPEC.md). Points, stages and the stage a reference means are [AKASHA-8](../AKASHA-8/SPEC.md), and spans and the calendar [AKASHA-3](../AKASHA-3/SPEC.md). Refusal stages are [AKASHA-1](../AKASHA-1/SPEC.md). Who knows what, and the source questions listed beside the route question, are [AKASHA-4](../AKASHA-4/SPEC.md); taking part in an event is one way of coming to know it.

## Alternatives considered

**Joining partway as events of its own.** A game or a meeting could be split at each arrival and departure. The meeting stops being one event, and who was at it is spread over its parts, where `from` and `to` keep one event and give each entry its own stretch of it.

**Joining partway as `location` effects**, one to arrive and one to leave. A `location` puts its entity at a place at one instant, so it says nothing of the hour between, and leaving needs a place to go to.

**A travel time from the routes that serve a trip alone.** An earlier draft read a trip to a town by the routes of the town and of what contains it, and not by those of its hall. With ten hours to the town and two to the hall in it, a visit to the hall five hours on was accepted and one to the town refused, and a history could have a traveller in the hall and not in the town.

**The greatest time of the routes that serve a trip.** Each route could bound every trip into its places, so that ten hours to the town held for its hall too. Two routes of one pair, a road and a faster path, are two ways and the faster counts, and the route to the hall is one more way into the town.

**A period of two anchors.** An earlier draft gave a period as `from` and `until` anchors. A path across the tidal flats is open only on spring-tide evenings, again and again: as a route open for good it lets a crossing at three in the afternoon pass. A time says one stretch and a recurring one alike.

**Routes without a period.** A gate open only in an empire's era could then be recorded only as a route open for good, which lets later trips pass that the remaining routes forbid, or as no route, which refuses the emperor's crossing and return in one day.

**A trip's means and routes read across histories.** An earlier draft gave a trip a means where no other stay lay between in every history, and let it take a route where some history had an instant of the route's period inside it. What holds in one history was then read from the others, while a history is one course of the world and gives each proposition its value on its own ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): a trip that fell in winter in one history could take a ferry that ran only in summer, because in another history it fell in summer. Read in each history, the check still refuses only where every history fails.

**A trip's means as the later stay's, whatever lies between.** A pair of stays that skipped a stay between them took the means of the last leg. A walk to an inn and a carriage on from it then raise a false "by what way?" for each pair that holds the walk to the carriage routes. A trip that passes another stay is held to the general routes alone.

**Travel time as the least total over chains of routes.** The chains are the ways the records give, not every way. Refusing a trip faster than every recorded chain reads a missing route as no route, the closed world refused for knowledge ([AKASHA-4](../AKASHA-4/SPEC.md#alternatives-considered)). Such a trip goes to the open list with the time it took and the time the recorded routes take.

**One least time per pair of places, whatever the means.** A route gave the least time by any means. In a world where a carriage takes three days and a warp ten seconds, the warp's ten seconds bounded every trip, so "by carriage in two days" passed. A route with a means bounds only the trips that name it, and a general route still bounds every trip, so a warp the world's people all use is a general route, and one only a few can open is a route with its means. Akasha still holds no speeds or distances: a means's least time is what the author says it is.

**Matching a means against `way`.** `way` explains a move in the author's words and frees it from the routes; a means holds a trip to them. One field doing both would free a trip whose means was misspelt.

**A one-time warp as a route with no travel time.** A route holds for everyone at every time, so it would remove the bound between the two places for good. An explained move holds for one entity, once.

**Travel as a typical time.** A typical time is not a bound, so nothing could be refused on it. A route gives the least time, and the author who means "usually three days by horse" and also "they made it in two" writes the faster route.

**A `within` fluent changed by an effect of its own.** It adds a kind of effect, and leaves a place's containment apart from its own stays, so a ship could lie in a harbour while it takes part in a battle at sea.

**A place that ends with the place around it.** An earlier draft held a place to exist only where every place that contains it does, so that a village drowned by a reservoir took the houses in it with one record. It is a law of some worlds and not of all: an empire that fell took its cities, an event in one of them after the fall refused, and so did one in a city older than the empire. A ship in a harbour that fell did not exist until it was moved, and existed again after, with no record that says either, while a person in the harbour went on existing. Where the houses go with the village, the record of the drowning says so of each.

**Positions in any place, existing or not.** A history could put a stage between its stays in a place that is not there at that instant, a ship in a harbour that had fallen or in one built only in another branch. Somewhere no record names is always left to a position, so holding positions to places that exist refuses no batch.

**Every entity staying where it was put.** A person would stay where the last record put them until moved. Positions are free between stays because the records place a character only at events, and a missing record is not evidence that they stayed.

**Moving things as entities, not places.** It needs nothing, and those aboard a ship are recorded at the places the ship reaches. They no longer go with it: a stay in the cabin says nothing about where its sailor is.

## Notes

**Note.** While the event that moves a place runs, the place is where its position puts it, so `located` of what is inside it is mostly `open` there, false only where a route rules it out, or where the place asked of contains no place that exists then. An author who wants the ship at sea through a voyage records it there: a move to the sea at the start and to the harbour at the end.

**Note.** A stage of a place that starts from the stop of another ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)) starts at its `within`, not where the stage it continues was. No round has met a place that splits or comes back; it is decided when one does.

**Note.** Where the `within` of a hall leads up to a town, no event moves the hall or a place on the way or has one take part, and neither these nor the town have an `exists` effect, `located` at the hall is `true` only where `located` at the town is, in each history, whatever else moves ([proof/PROOF.md](proof/PROOF.md#4-who-is-in-a-hall-that-stays-in-its-town-is-in-the-town)). A route that leads on a trip to the hall leads on the one to the town, and one that serves the trip to the town serves the one to the hall, so a stay too near for the town is too near for the hall.

**Note.** Because each pair of stays is judged on its own, several stays that each fit pairwise but cannot all fit together in one history are not refused. Finding that is a search over orderings, which grows exponentially with the stays of one stage. Judged this way, a reason's `gap` and `needed` show the failure it names.

**Note.** An entity's positions are held to its stays only through the clause of `located` that reads the travel time, the fourth, and not to one another: two statements that put an entity at two places at instants closer than any route between them, where no stay decides either, are both accepted. Only stays are compared by the checks.

**Note.** A way whose least time changed in the world, such as a road improved in some year, is two routes with periods, one before and one after the event that changed it. A trip before the event is held to the old route, and moving the event moves which trips are.

**Note.** Where a place ends, what was in it goes on existing, and where it is then is `open` until a record puts it somewhere: whether a city of a fallen empire lies in the kingdom that held the empire is for the author to say, with a `location` effect for the city. A place put in one that comes later, a city older than its empire, lies in it from the time the empire does.
