# AKASHA-4: Knowledge and whereabouts

Status: draft

## Summary

Who knows what, and who is where, follow from the records the same way dates do. A character knows an event when a record shows a way they came to know it: they were there, they learned it, it was public, or a record has them act on it or tell it. A character can also know a proposition, such as who took part in an event or who someone is, by learning it, acting on it or telling it, or by knowing the event it says someone took part in. What is known is true, so a record that has a character learn something false is refused. Akasha does not reason for the knower: knowing an event gives who took part in it, and knowing a proposition gives nothing else. Knowing goes on until a record stops it, as any fluent does. A record that is missing is not evidence that something did not happen, so knowledge and whereabouts are open where no record decides them: the histories differ in when a character came to know something and in where they were between the records that place them. They are false only where the records rule them out: the event had not happened yet, a record has the character stop knowing it, a statement says the character did not know, or the character was too far away to be there. Knowledge asserted without a way of coming to know it is accepted and listed as an open question.

## Motivation

An archive is filled in a little at a time, and the author often says only the last step. "The baron told the party at dawn" does not say how the baron knew. In round 6 the engine read every unrecorded way of knowing as "did not know", refused that answer, and asked the author how the baron had heard. The answer named guards, whose own knowledge then had no source, and the questions chained (Q6 to Q8) without anything being contradictory. Refusing there breaks the rule that only what is surely contradictory is refused ([README](../README.md)), and it makes the author fill in links they did not care about before they may record what they did.

Knowing can also end. In round 14 a narrator forgot, in his sleep, the night he had started a generator, and the book's premise was refused: he took part in the event, so he knew it for good. Knowing is a state like being a general, with a start and a stop that events give.

An event is known whole, and stories turn on knowing part of one. In round 10 a man found a lantern and did not know who had left it, and in round 14 a character saw a safe standing open and did not know who had opened it; each author split one event in two to say it. In round 14 a witness who took one man for the owner knew the event she saw, and so knew who had done it, while she believed it was the owner. In round 15 a man did not know that a young stranger was a woman's husband, and a child's name was a fact only two people knew. Each of these is a proposition the records can already state, a `did` with its entity and role or a fluent; what was missing was knowing one.

Whereabouts have the same shape. A character is somewhere at every moment, but the records place them only at events. Between events the records leave them unplaced, and Akasha can say they were not somewhere only when getting there was impossible.

A place can be moved as well. A ship people sail in, a tree that walks with a village in its hollow, a city ceded to another kingdom: each is a place others are in, and where it lies changes. With `within` fixed for all time, a sailor in the cabin was in the home harbour wherever the ship went. A place is an entity, so it is somewhere at each instant, and what contains it is where it is then. Space changes only by a record, so a place stays where it was put until a record moves it, and what is in it goes with it.

Impossible means impossible by the records, not by any physics. A world may have portals, spells or storms that carry people off, and Akasha holds no model of what its world allows. Routes say how fast anyone can go between two places; a record that says how someone got somewhere else says the rest.

## Rules

### Event fields read here

The forms of these fields are [AKASHA-5](../AKASHA-5/SPEC.md)'s. What each means:

| field | meaning |
|---|---|
| `place` | where the event happens |
| `participants` | those present at the event, each entry a stage of its entity ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)) there over the entry's presence, the whole event unless its `from` or `to` says otherwise ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)). An entry's `place`, where given, is where that participant is when it differs from the event's place, and an entry with `"knows": false` does not come to know the event by taking part |
| `involves` | those the event concerns who are not present |
| `public` | everyone comes to know the event |
| `uses` | each entity named, in the stage its entry means, acts on knowing the event its `of` names, or the proposition its `that` gives |
| `learns` effect | the entity comes to know each event `of` names, or the proposition `that` gives, told by `from` where given; with `ends`, it stops knowing each of them; `way`, where given, says how it came to know |
| `location` effect | the entity is at the place at the end of the event, and a place stays there until it is moved (Whereabouts in one history); `way`, where given, says how it got there; `means`, where given, names the means it came by |

A place entity's `within` names the place that holds it until an event moves it. A place is an entity, so it is somewhere at each instant it holds, and in one history a place *p* **contains** a place *q* at an instant *t* when *p* is *q*, or `{"located": {"entity": q, "place": p, "at": t}}` is `true` there (Whereabouts in one history): a place contains itself, the places that are in it at that instant, and so on down. A `within` that forms a cycle between places refuses at the shape stage of [AKASHA-1](../AKASHA-1/SPEC.md).

An event's `place`, the `place` of an entry of its `participants` and the `place` of a `location` effect are references to the place ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)), like any reference to an entity: the stage of the place a reference means holds the event, or, for the `place` of a participant entry, the entry's presence. A place exists at an instant only where every place that contains it there exists, so at each instant of the event, or of the entry's presence, a stage of each place that contains the place there holds that instant as well. Each of these is a time constraint. A place with no `exists` effect of its own or of a place that contains it is in world time throughout, so it holds every event.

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

A **trip** from one stay (below) to a later one of the same stage leaves at the end of the first and arrives by the start of the second. In a history, its **means** is the `means` of the `location` effect that gives the later stay, where there is one and no other stay of the stage lies between the two there; otherwise it has none. A stay lies **between** two others when it starts no earlier than the end of the earlier and ends no later than the start of the later. In a history, a trip may take a route unless no instant the route's `period` allows lies there after the trip leaves and before it arrives. A route **serves** a trip between two places when the trip may take it and one of the route's places contains the one and the other contains the other. Containment on a trip is read where the trip is: the place it leaves at the instant it leaves, and the place it arrives at at the instant it arrives. The **travel time** of a trip is the least `travel` of the general routes that serve it; for a trip with a means, it is the greater of that and the least `travel` of the routes with that means that serve it, where either exists. It is 0 when one place contains the other, at the instant the trip leaves or the instant it arrives. With no such route there is no travel time, and only being in both at once is ruled out (Checks). A route bounds every way between its places, so a trip that passes through other places is held to it as well.

The **known-way time** of a trip between two places *p* and *q* is the least total `travel` over chains of routes the trip may take, general routes for a trip without a means and routes with its means for one with, each joined to the next at the same place, that start at a place containing *p* but not *q* and end at a place containing *q* but not *p*. It is what the recorded routes take, not a bound: a way no record gives may be shorter. With no such chain there is no known-way time.

### Ways of knowing

A **way** an entity *x* knows an event *e* is a record that puts *x*'s knowing at a point:

| way | record | point |
|---|---|---|
| `participant` | an entry for *x* in the `participants` of *e*, without `"knows": false` | the start of the entry's presence |
| `learns` | an event *l* with a `learns` effect of *x* of *e* without `ends` | the end of *l* |
| `tells` | an event *l* with a `learns` effect of someone of *e* whose `from` names *x* | the start of *l* |
| `uses` | an event *u* whose `uses` has *x* of *e* | the start of *u* |
| `public` | *e* is `public`, for each stage of *x* that holds the end of *e*, in each branch *e* holds in | the end of *e* |

`participant`, `learns` and `public` are **sources**: they say how *x* came to know. `tells` and `uses` only say that *x* knew by then, and are not changes of knowing (below). Learning takes the learning event: what a character is told, they know from the end of the telling, so "she first learned it when he told her" is that she did not know it at the telling's start. A **stop** of *x* knowing *e* is the end of an event with a `learns` effect of *x* with `ends`, of *e* or that a `did` of *e* (below). What made *x* stop knowing, a potion, an accident or the years, is the event's own; Akasha reads only the effect.

Each way and each stop counts at its point in a stage of *x* ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)): a `participant` way in the stage its entry means, a `learns` way or a stop in the stage its effect's reference means, a `uses` way in the stage its `uses` entry means, a `tells` way in the stage its `from` means as a reference to *x* ([AKASHA-5](../AKASHA-5/SPEC.md#effects)), and a `public` way in each stage that holds the end of *e*. A point where *x* is out of world time counts at the personal time [AKASHA-8](../AKASHA-8/SPEC.md#personal-time) gives there.

A `learns` effect is of the event its `of` names, or, where `of` is an event selector ([AKASHA-5](../AKASHA-5/SPEC.md)), in one history of each event the selector picks there that starts no later than the end of the effect's own event. `{"during": <time>}` picks every event whose start the time allows, and `{"involves": <id>}` every event the entity is a participant of or involved in, each among the events that hold in the branch the effect is read in ([AKASHA-9](../AKASHA-9/SPEC.md)). An event picked in some histories and not in others makes what rests on it `open` where it matters ([AKASHA-2](../AKASHA-2/SPEC.md)).

Coming to know an event never comes before it in world time: every source of *x* knowing *e* puts its point no earlier than the start of *e*. This is a time constraint of the record that gives the source, refused at the time stage of [AKASHA-1](../AKASHA-1/SPEC.md) when no history meets it. A `tells` or `uses` way is held to it through the coming to know it rests on (below), which may lie in an earlier stage of *x* at a later instant of world time. Two `learns` sources are not held to it. One with `way` is an **explained learning**: the record says how *x* came to know what had not yet happened, a vision or a prophecy. One with `from` is held to it through the teller instead, whose `tells` way rests on the teller's own coming to know, so knowing ahead of an event passes from one who knew to another only where it began in an explained learning. Knowing stays factive: what is learned ahead must still happen.

An entity *x* may also know a **proposition** *p* ([AKASHA-2](../AKASHA-2/SPEC.md)), the `that` of a `learns` effect or of a `uses` entry. Two propositions are the same proposition when they are equal ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)). A way *x* knows *p* is one of these, and counts in a stage of *x* as the way of an event with the same name does:

| way | record | point |
|---|---|---|
| `learns` | an event *l* with a `learns` effect of *x* that *p* without `ends` | the end of *l* |
| `tells` | an event *l* with a `learns` effect of someone that *p* whose `from` names *x* | the start of *l* |
| `uses` | an event *u* whose `uses` has *x* that *p* | the start of *u* |

`participant` and `public` are ways of knowing events only. A `learns` way of *p* is a source; `tells` and `uses` ways only say that *x* knew *p* by then. A **stop** of *x* knowing *p* is the end of an event with a `learns` effect of *x* that *p* with `ends`, and counts in the stage its effect's reference means.

A `did` whose `event` is *e*, in any of its forms, is a `did` **of** *e*. Knowing an event is knowing each `did` of it that is true (Knowledge in one history), so a stop of *x* knowing a `did` of *e* is also a stop of *x* knowing *e*, at the same point. Akasha derives no other proposition from one that is known: knowing *p* is not knowing what *p* entails. Nor is knowing an event knowing what was said in it: a `says` of *e* ([AKASHA-2](../AKASHA-2/SPEC.md#propositions)) is not a `did` of it, as what its effects changed is not, so one who took part and tells what was said there with no source of knowing that `says` raises the source question (Open questions). A `did` with a role is not the `did` without it, and `located` in a room is not `located` in the house around it, so knowing asked in another form than the one recorded is what the records leave of that form, usually `open`.

Knowing is factive. A `learns` effect that *p* without `ends`, and a `uses` entry that *p*, **assert** *p* as a statement does ([AKASHA-2](../AKASHA-2/SPEC.md#facts)), in each branch their event holds in: only the histories in which *p* is `true` remain, and a batch that leaves none refuses at the time stage of [AKASHA-1](../AKASHA-1/SPEC.md). Learning something false is a `believes` ([AKASHA-2](../AKASHA-2/SPEC.md#claims)).

The events a proposition **names** are those whose ids it holds, itself or in a proposition inside it, as the `event` of a `did`, `knows` or `says`, a `stage`, the `a` or `b` of a `precedes`, or an anchor, alone or inside a time ([AKASHA-8](../AKASHA-8/SPEC.md)). Coming to know a proposition never comes before what it names: every source of *x* knowing *p* puts its point no earlier than the start of each event *p* names. This is a time constraint of the record that gives the source, as for events, with the same two `learns` sources free of it, and a `tells` or `uses` way of *p* is held to it through the coming to know it rests on. A proposition that names no event, such as one placed by dates alone, has no such bound.

In a world with branches ([AKASHA-9](../AKASHA-9/SPEC.md)), the ways and stops of knowing in a branch are those the records holding there give, and a `learns` of an event that holds only in other branches is a way of knowing it in the learner's branch. A stage also knows by the ways of its predecessors in other branches, as [AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches) gives.

### Knowledge in one history

Knowing is a fluent of *x* and *e*, held by the rule [AKASHA-5](../AKASHA-5/SPEC.md#fluents) gives fluents, in *x*'s personal order: *at or before* and *after* below compare personal times, of each way and stop in the stage it counts in, and of an instant *t* in the stage the reference to *x* means there. So a later stage knows what an earlier stage came to know, whatever their order in world time. Its **changes** are recorded: the point of each source of *x* knowing *e* is a start, and each stop of *x* knowing *e* is a stop. No change is assumed: without a recorded stop, knowing goes on, and coming to know it again is another source.

Before the first change, a history gives the value ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): one instant, in a stage of *x* that holds it, at which *x* came to know *e* through no recorded way, or none, and it gives one where a `tells` or `uses` way of *x* knowing *e* lies before the first change. In a branch *e* does not hold in, it gives none. The instant is not before the start of *e* in world time, and not after the point of any such way.

In one history, `{"knows": {"entity": x, "event": e, "at": a}}` at an instant *t* is

- `true` when *x* has a start at or before *t*, and no stop after that start and at or before *t*;
- `false` when *x* has a stop at or before *t*, and no start after that stop and at or before *t*;
- otherwise, where *x* has no change at or before *t*, `true` when the instant the history gives, in its stage, is at or before *t*, and `false` when it is after *t* or there is none.

A start and a stop at the same personal time leave it stopped.

Where *a* is an anchor, *t* is its point. Where *a* is a time, the proposition takes its value from the instants the time allows, as [AKASHA-8](../AKASHA-8/SPEC.md) gives.

So a statement that *x* knows *e* leaves only the histories in which *x* knows *e* at its point, whether a way is recorded or not, and a statement `not knows` only those in which *x* does not ([AKASHA-2](../AKASHA-2/SPEC.md)): where its `at` is an anchor, every source of *x* knowing *e* whose point is at or before that anchor's point then has a stop of *x* knowing *e* at or after its point and at or before the anchor's point, and so does every `tells` or `uses` way that lies before the first change and at or before that point. A statement that *x* does not know an event *x* surely came to know, with no stop between, leaves no history.

Knowing a proposition *p* is a fluent of *x* and *p* beside the knowing of events, held by the same rule in *x*'s personal order. Its changes are recorded: the point of each `learns` way of *x* knowing *p* is a start, and each stop of *x* knowing *p* is a stop. Before the first change, a history gives one instant, in a stage of *x* that holds it, at which *x* came to know *p* through no recorded way, or none, and it gives one where a `tells` or `uses` way of *x* knowing *p* lies before the first change. It gives none where *p* is `false` in that history. The instant is not before the start of any event *p* names in world time, and not after the point of any such way.

In one history, `{"knows": {"entity": x, "that": p, "at": a}}` at an instant *t* is `true` when *p* is `true` and either *x* knows at *t* an event of which *p* is a `did`, or the fluent of *x* and *p*, read by the three clauses above with its own changes and instant, is `true` at *t*. Otherwise it is `false`. *a* is read as for an event. So a statement `not knows` that *p* leaves only the histories in which *x* does not know *p* at its point, and so, where *p* is `true`, does not know there the event *p* is a `did` of.

### Whereabouts in one history

A stage of an entity ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)) is **present** at a place over an interval when an entry of an event's `participants` that means it is at that place (the entry's own `place`, or else the event's), over the entry's presence ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)), or at the end of an event with a `location` effect for it at that place, at that instant alone, or longer for a place (below). A **stay** is one such interval, and is the stage's: its being there by one entry of one event, or by one event's `location` effect. A stage of a place stays where it was put until it is moved. The stay a `location` effect for it gives lasts from the end of its event, and its `within`, where it has one, gives it a stay at that place from the start of the stage. Each lasts until the earliest start, at or after its own start, of another event with a `location` effect for that stage, or else the end of the stage. These are its **lasting** stays. While one holds, the place's position is the stay's place: it lies in that place and in no place inside it. A place with no `within` lies in no other place until a `location` effect moves it. Between its lasting stays, as while the event that moves it runs, a place is where its position puts it, as any entity between its stays. Its stays as a participant are stays as for any entity and do not move it. Stays are compared only within one stage: two stages of one entity may be at two places at one instant, and their stays never need travel between them. The **time between** two stays is 0 where they share an instant, and otherwise the length from the end of the earlier to the start of the later.

A `location` effect with `way` is an **explained move**: the record says how the entity got to the place, in the author's words. A stay is **before** an explained move of a stage when it is that stage's stay as a participant of the move's own event, or ends no later than the move starts; it is **after** when it is the stay the move's effect gives, or starts no earlier than the move ends. Two stays one of which is before the move and the other after, in every history, are not compared by the checks below: the move is how the entity got across. Stays on the same side are compared as usual, so walking on from where the move left the entity is held to the routes. The move lies **between** a stay and an instant when the stay is before it and the instant is no earlier than the move's end, or the stay is after it and the instant is no later than the move's start: where the stage was before the move bounds nothing after it, and where it is after the move bounds nothing before it.

A history gives each stage of an entity, at each instant it holds, a **position** ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): a place of the world, or somewhere no record names. Only the last clause below reads it, where the stays leave `located` undecided.

In one history, `{"located": {"entity": x, "place": p, "at": a}}` at an instant *t* is

- `false` when the reference to *x* means no stage at *t*: *x* does not exist there;
- otherwise `true` when *x* is *p*: a place that exists is at itself;
- otherwise `true` when the stage it means has a stay that holds *t* at a place *p* contains at *t*;
- otherwise `false` when that stage has a stay at a place *q* that *p* does not contain at *t*, no explained move of that stage lies between that stay and *t*, and *t* is nearer to that stay than the travel time of the trip between that stay and *p* at *t*, or, where there is no travel time, *t* is an instant of that stay;
- otherwise `true` when that stage's position at *t* is a place *p* contains at *t*, and `false` when it is not.

A history leaves no place inside a place it contains: where, at an instant, a place's stays or its position put it in a place other than itself that it contains there, the records allow no such history.

Where *a* is an anchor, *t* is its point. Where *a* is a time, the proposition takes its value from the instants the time allows, as [AKASHA-8](../AKASHA-8/SPEC.md) gives.

### Checks

The checks stage of [AKASHA-1](../AKASHA-1/SPEC.md) refuses a batch when a stage of an entity has a pair of stays that fails `travel` in every history the records allow. Each pair is judged on its own:

- `travel`: a pair of stays of one stage fails when they are at places neither of which contains the other, at the instant the trip between them leaves or the instant it arrives, no explained move of that stage lies between them, and the time between them is less than the travel time of the trip between them, or, where there is no travel time, is 0;

A reason of a refusal at the checks stage names the check in `check` and has these fields beside it:

| check | field | value |
|---|---|---|
| `travel` | `entity` | the entity |
| | `stays` | the ids of the records that give the two stays, in ascending code point order: an event, or for a lasting stay a place's `within` gives, the place |
| | `gap` | the most time between the two stays the histories allow, a bound ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)) |
| | `needed` | the least travel time the trip may have, in granules of the reference calendar's last unit, or 0 where there is none |
| | `route` | the least id of the routes that give that travel time, or `null` where there is none |

### Open questions

Akasha lists, among what the records leave open:

- each entity and event for which the entity tells *e* or acts on it, and no source of the entity's knowing *e* has its point, in every history, at or before that telling or acting in the entity's personal order with no stop of the entity's knowing *e* at or after that point and at or before the telling or acting: "how did *x* come to know *e*?";
- each entity and proposition *p* for which the entity tells *p* or acts on it, and no source of the entity's knowing *p* has its point, in every history, at or before that telling or acting in the entity's personal order with no stop of the entity's knowing *p* at or after that point and at or before the telling or acting, nor, where *p* is a `did` of an event *e*, a source of the entity's knowing *e* placed the same way with no stop of its knowing *e* between: "how did *x* come to know that *p*?";
- each entity with two stays of one stage at places *p* and *q*, neither containing the other, in every history, at the instant the trip between them leaves or the instant it arrives, between which there is a known-way time, with less time between the two stays in every history than that known-way time: "by what way did *x* get between *p* and *q*?".

The list is derived from the records, and [AKASHA-6](../AKASHA-6/SPEC.md#open-questions) writes it. Adding a source after the last stop before the telling or acting empties an entry of either of the first two kinds, and adding a route, or moving either stay, empties the third.

## Interactions

Truth across histories, claims and statements are [AKASHA-2](../AKASHA-2/SPEC.md), whose `knows` and `located` this spec gives meaning in one history. Knowing across branches, and each check run in each branch, are [AKASHA-9](../AKASHA-9/SPEC.md). Points, stages, the stage a reference means and personal order are [AKASHA-8](../AKASHA-8/SPEC.md), and spans and the calendar [AKASHA-3](../AKASHA-3/SPEC.md). The fluent rule knowing follows is [AKASHA-5](../AKASHA-5/SPEC.md). Refusal stages are [AKASHA-1](../AKASHA-1/SPEC.md).

## Alternatives considered

**Closed-world knowledge: no recorded source means the entity does not know.** It refuses what is only unrecorded, which is not a contradiction, and in round 6 it turned every last-hop answer of the author into a refusal and a new question.

**Acting on knowledge and telling it as checks that need a source.** The same closed world, applied at the checks stage. Treating them as ways of knowing keeps what the author said and moves the missing link to the open list, where the author can fill it when they care to.

**Knowing that never ends.** An earlier draft held that knowing, once come to, does not end, so a history gave each entity and event one instant of coming to know. In round 14 a narrator who forgot his own night could not be written: the book's premise refused at the time stage, and a relation fluent standing in for memory needed an effect for each forgotten event and silently failed where one was missed.

**A separate `forgets` effect.** Forgetting is not a concept of Akasha's, only the stop of a state. A `learns` effect with `ends` stops knowing as `relation` effects with `ends` stop their fluents, and the cause stays the event's own (round 14).

**Knowing may end without a record.** Every `knows` after learning would then be `open`, which turns the knowledge checks off: no statement could ever say that a character surely knew.

**Open after a stop, since an unrecorded way could restart it.** It is the open world before the first change, carried past a stop. It would make a recorded stop say nothing a statement could not: a `not knows` statement alone would settle the same answer, and the stop would only allow it. After a recorded change the latest recorded change decides, as for every fluent.

**Knowing an event in parts**, a `learns` of an event `without` its participants. It says the "who" of rounds 10 and 14 and not round 15's husband or name, and each later part of an event, where, when or what it changed, would need a mark of its own.

**Knowing as a true belief**: `knows` that *p* where the entity holds a `believes` claim of *p* and *p* is true. It needs no new effect, but a claim never refuses, so a learning that contradicts the canon would pass, such as the round 14 witness recorded as learning that the owner went to the shed where the records say another man went. Telling and the source question also belong to learning, not to believing.

**Foreknowledge as belief.** A seer's vision recorded as a `believes` claim is not factive: a vision that comes true and one that does not read alike, nothing refuses a vision the canon contradicts, and the seer's telling of it raises the source question with no answer. `way` already frees a record from the causal structure of the world, a move from the routes, and frees a learning from the order of events the same way.

**Every `learns` held to the order, the told one's included.** A king told the seer's vision on day 1 of a fall on day 30 would need a `way` of his own, saying again what the teller's record says. The telling is held through the teller, as it already is for the teller's `tells` way.

**Knowing what follows**, closure of knowing under consequence. Akasha would need inference over every form of proposition, and a knower would know everything their knowledge entails, the opposite of what a mystery needs.

**`that` only for `did`.** It covers the "who" of the three rounds and makes a case of one form, and leaves round 15's relation and name. Propositions are already the language of claims and statements.

**Joining partway as events of its own.** Rounds 15 and 18 split a game and a meeting at each arrival and departure. The meeting stops being one event, and who was at it is spread over its parts, where `from` and `to` keep one event and give each entry its own stretch of it.

**Joining partway as `location` effects**, one to arrive and one to leave. A `location` puts its entity at a place at one instant, so it says nothing of the hour between, and leaving needs a place to go to.

**A period of two anchors.** An earlier draft gave a period as `from` and `until` anchors. In round 10 a path across the tidal flats was open only on spring-tide evenings, again and again: as a route open for good it let an author's crossing at three in the afternoon pass, and the slip was found only by reading the records. A time says one stretch and a recurring one alike.

**Routes without a period.** In round 7 a gate open only in an empire's era could be recorded only as a route open for good, which let two later trips pass that the remaining routes forbade, or as no route, which refused the emperor's recorded crossing and return in one day.

**A trip's means and routes read across histories.** An earlier draft gave a trip a means where no other stay lay between in every history, and let it take a route where some history had an instant of the route's period inside it. What holds in one history was then read from the others, while a history is one course of the world and gives each proposition its value on its own ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): a trip that fell in winter in one history could take a ferry that ran only in summer, because in another history it fell in summer. Read in each history, the check still refuses only where every history fails.

**A trip's means as the later stay's, whatever lies between.** A pair of stays that skipped a stay between them took the means of the last leg. In round 11 a walk to an inn and a carriage on from it raised ten false "by what way?" questions, for pairs that held the walk to the carriage routes. A trip that passes another stay is held to the general routes alone.

**Travel time as the least total over chains of routes.** The chains are the ways the records give, not every way. Refusing a trip faster than every recorded chain reads a missing route as no route, the closed world refused for knowledge above. Such a trip goes to the open list with the time it took and the time the recorded routes take.

**One least time per pair of places, whatever the means.** A route gave the least time by any means. In a world where a carriage takes three days and a warp ten seconds, the warp's ten seconds bounded every trip, so "by carriage in two days" passed. A route with a means bounds only the trips that name it, and a general route still bounds every trip, so a warp the world's people all use is a general route, and one only a few can open is a route with its means. Akasha still holds no speeds or distances: a means's least time is what the author says it is.

**Matching a means against `way`.** `way` explains a move in the author's words and frees it from the routes; a means holds a trip to them. One field doing both would free a trip whose means was misspelt.

**A one-time warp as a route with no travel time.** A route holds for everyone at every time, so it would remove the bound between the two places for good. An explained move holds for one entity, once.

**Travel as a typical time.** A typical time is not a bound, so nothing could be refused on it. A route gives the least time, and the author who means "usually three days by horse" and also "they made it in two" writes the faster route.
**A `within` fluent changed by an effect of its own.** It adds a kind of effect, and leaves a place's containment apart from its own stays, so a ship could lie in a harbour while it takes part in a battle at sea.

**Every entity staying where it was put.** A person would stay where the last record put them until moved. Positions are free between stays because the records place a character only at events, and a missing record is not evidence that they stayed.

**Moving things as entities, not places.** It needs nothing, and those aboard a ship are recorded at the places the ship reaches. They no longer go with it: a stay in the cabin says nothing about where its sailor is.

## Notes

**Note.** While the event that moves a place runs, the place is where its position puts it, so `located` of what is inside it is mostly `open` there, false only where a route rules it out. An author who wants the ship at sea through a voyage records it there: a move to the sea at the start and to the harbour at the end.

**Note.** A stage of a place that starts from the stop of another ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)) starts at its `within`, not where the stage it continues was. No round has met a place that splits or comes back; it is decided when one does.

**Note.** Because each pair of stays is judged on its own, several stays that each fit pairwise but cannot all fit together in one history are not refused. Finding that is a search over orderings, which grows exponentially with the stays of one stage. Judged this way, a reason's `gap` and `needed` show the failure it names.

**Note.** An entity's positions are held to its stays only through the second clause of `located`, and not to one another: two statements that put an entity at two places at instants closer than any route between them, where no stay decides either, are both accepted. Only stays are compared by the checks.

**Note.** Whether a character recognised someone or knows a person by face has no form yet. Round 6 recorded Bas as concerned but not present to avoid saying he knew he was seen, and Iska's recognising him as acting on a wanted poster she saw.

**Note.** A `tells` or `uses` way after a stop, with no source after the stop, is accepted and raises the source question, though `knows` is `false` there in every history: a missing way of coming to know again is unrecorded, not contradictory. A statement that the entity knows the event there leaves no history, because the stop is the latest recorded change.

**Note.** A stop makes knowing hold in more than one region of the points, and a `during` selector picks events by where their starts lie. A statement that reads either is a disjunction whose cost the Notes of [AKASHA-8](../AKASHA-8/SPEC.md) give.

**Note.** Something found without knowing who did it is a `learns` that `{"did": {"event": "ev_lantern"}}`, the event having happened, in the event of the finding. It keeps one event where rounds 10 and 14 split it in two.

**Note.** A witness who does not see who did it has an entry with `"knows": false` in the event and a `learns` that `{"did": {"event": e}}` in the same event. Taking one person for another is a `believes` of `{"did": {"entity": "owner", "event": e}}` beside it, a claim that comes out `false`.

**Note.** Who someone is is a `did` with its role, such as `{"did": {"entity": "young_man", "event": "ev_wedding", "role": "groom"}}`, or a `relation` fluent at an anchor. A secret fact is an `attribute` fluent at an anchor, or the event of telling it, as round 15 recorded a child's name. Either works: the fluent is known as a proposition, the telling as an event.

**Note.** One who forgets who left the lantern has a stop of knowing `{"did": {"entity": "x", "event": "ev_lantern"}}`, which is a stop of knowing the leaving as well. If they still know that it happened, a `learns` that `{"did": {"event": "ev_lantern"}}` in the same event says so, and its start and the stop of the event lie at the same point.

**Note.** A `public` event is known whole, who took part included. Where everyone knows that something happened and not who did it, the hidden act is an event of its own, as round 10's lantern was hung, in an event of its own, before the festival that drew it. No round has yet needed a public event with a hidden participant; if one does, `public` is where the design would change.

**Note.** Taking part is a way of knowing unless the entry says `"knows": false`: a default the records override where they say otherwise. In round 13 a woman asleep in a burning house did not know the fire had started (#8), and in round 15 a child of one at his father's parting never knew his father's face (#9). Each could be said only with a stop of knowing at a later event that had nothing to do with it.

**Note.** A participant is present over its entry's presence: one who sits down in the middle of a game, as in round 15, has an entry with `from`, and one who leaves a meeting for an hour and comes back, as in round 18, has two entries, the first with `to` and the second with `from`. Knowing the event is still knowing it whole, who took part included, so one who comes late knows who left before she came. Where that is wrong for the story, her entry has `"knows": false` and a `learns` that what she saw, as for a witness who does not see who did it (above).

**Note.** A way whose least time changed in the world, such as a road improved in some year, is two routes with periods, one before and one after the event that changed it. A trip before the event is held to the old route, and moving the event moves which trips are.

**Note.** A place reference holds the places around it because a place made or unmade is said once, of the largest place it happens to. In round 16 a village was drowned by a reservoir in one course, and a 2020 visit to a house in it was accepted, since only the village had a stop and the house none (#21). Holding each place that contains the one named refuses the visit there.

**Note.** A `public` event is a way of knowing only in the branches it holds in. In round 16 a flood that drowned a girl in one course was public there, and her mother knew it in that course and not in the other, where it never happened, with no statement written (#2).
