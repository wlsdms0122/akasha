# AKASHA-4: Knowledge

Status: draft

## Summary

Who knows what follows from the records the same way dates do. An entity knows an event when a record shows a way it came to know it: it was there, it learned it, the event was public, or a record has it act on it or tell it. An entity can also know a proposition, such as who took part in an event or who someone is, by learning it, acting on it or telling it, or by knowing the event it says someone took part in. What is known is true, so a record that has an entity learn something false is refused. Akasha does not reason for the knower: knowing an event gives who took part in it, in a branch it holds in, and knowing a proposition gives nothing else. Knowing goes on until a record stops it, as any fluent does. A record that is missing is not evidence that something did not happen, so knowledge is open where no record decides it: the histories differ in when an entity came to know something. It is false only where the records rule it out, as where the event had not happened yet, a record has the entity stop knowing it, or a statement says the entity did not know. Knowledge told or acted on without a way of coming to know it is accepted and listed as an open question.

## Motivation

An archive is filled in a little at a time, and the author often says only the last step. "The baron told the party at dawn" does not say how the baron knew. Read every unrecorded way of knowing as "did not know", and that answer is refused and the author asked how the baron had heard. Say that guards told him, and the guards' own knowledge has no source: the questions chain without anything being contradictory. Refusing there breaks the rule that only what is surely contradictory is refused ([README](../README.md)), and it makes the author fill in links they did not care about before they may record what they did.

Knowing can also end. A narrator forgets, in his sleep, the night he started a generator. If one who took part in an event knew it for good, his story could not be told. Knowing is a state like being a general, with a start and a stop that events give.

An event is known whole, and stories turn on knowing part of one. A man finds a lantern and does not know who left it, and another sees a safe standing open and does not know who opened it. A witness who takes one man for the owner knows the event she saw and not who did it. A man does not know that a young stranger is a woman's husband, and a child's name is a fact only two people know. Each of these is a proposition the records can state, a `did` with its entity and role or a fluent, so what one knows may be a proposition as well as an event.

And what one knows need not wait for it to happen. A seer knows of a fall before it comes, and one who lived through it and went back tells of it. Each says how the knowing came about, and two who only tell each other the same thing to come do not, so what is told ahead has to lead back to one who knew.

## Rules

### Event fields read here

The forms of these fields are [AKASHA-5](../AKASHA-5/SPEC.md)'s. What each means:

| field | meaning |
|---|---|
| `participants` | those present at the event ([AKASHA-11](../AKASHA-11/SPEC.md#event-fields-read-here)), and an entry with `"knows": false` does not come to know the event by taking part |
| `involves` | those the event concerns who are not present |
| `public` | everyone comes to know the event, each on their own: not common knowledge, which would also have each know that the others know |
| `uses` | each entity named, in the stage its entry means, acts on knowing the event its `of` names, or the proposition its `that` gives: a knowledge precondition of the act |
| `learns` effect | the entity comes to know each event `of` names, or the proposition `that` gives, told by `from` where given; with `ends`, it stops knowing each of them; `way`, where given, says how it came to know; `lasts`, where given, how long it knows them when no other change stops it ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)) |

### Ways of knowing

A **way** an entity *x* knows an event *e* is a record that puts *x*'s knowing at a point:

| way | record | point |
|---|---|---|
| `participant` | an entry for *x* in the `participants` of *e*, without `"knows": false` | the start of the entry's presence |
| `learns` | an event *l* with a `learns` effect of *x* of *e* without `ends` | the end of *l* |
| `tells` | an event *l* with a `learns` effect of someone of *e* whose `from` names *x* | the start of *l*, or a later one inside it (below) |
| `uses` | an event *u* whose `uses` has *x* of *e* | the start of *u*, or a later one inside it (below) |
| `public` | *e* is `public`, for each stage of *x* that holds the end of *e*, in each branch *e* holds in | the end of *e* |

`participant`, `learns` and `public` are **sources**: they say how *x* came to know. `tells` and `uses` only say that *x* knew by then, and are not changes of knowing (below). Learning takes the learning event: what an entity is told, it knows from the end of the telling, so "she first learned it when he told her" is that she did not know it at the telling's start. No one tells of a thing or acts on it before it has begun, so where *e* starts inside *l* or *u*, after its start and no later than its end, the point of the way is the start of *e*: one who tells at a feast of the glass that broke there knew of it from when it broke. A **stop** of *x* knowing *e* is the end of an event with a `learns` effect of *x* with `ends`, of *e* or that a `did` of *e* (below), or the lapse of a `learns` effect of *x* with `lasts` that is a `learns` way of *x* knowing *e*, where it happens ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)). What made *x* stop knowing, a potion, an accident or the years, is the event's own; Akasha reads only the effect.

Each way and each stop counts at its point in a stage of *x* ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)): a `participant` way in the stage its entry means, a `learns` way or a stop in the stage its effect's reference means, a `uses` way in the stage its `uses` entry means, a `tells` way in the stage its `from` means as a reference to *x* ([AKASHA-5](../AKASHA-5/SPEC.md#effects)), and a `public` way in each stage that holds the end of *e*. A point where *x* is out of world time counts at the personal time [AKASHA-8](../AKASHA-8/SPEC.md#personal-time) gives there.

A `learns` effect is of the event its `of` names, or, where `of` is an event selector ([AKASHA-5](../AKASHA-5/SPEC.md#effects)), in one history of each event the selector picks in that history, read in the branch the effect is read in ([AKASHA-9](../AKASHA-9/SPEC.md)), that starts no later than the end of the effect's own event, or, for an effect with `ends`, of each it picks, as one may cease to know in her own later time what lies later in the world's. So `{"entity": <id>}` is of every event the entity takes part in, is involved in or is named in an effect of, the effect's own event among them where one of its effects names the entity; `{"place": <place id>}` is of every event at a place within the given one; and `{"entity": <id>, "during": <time>}` is of each of the entity's events whose start the time allows. An event picked in some histories and not in others makes what rests on it `open` where it matters ([AKASHA-2](../AKASHA-2/SPEC.md)).

Coming to know an event never comes before it in world time: every source of *x* knowing *e* puts its point no earlier than the start of *e*. This is a time constraint of the record that gives the source, refused at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md) when no history meets it. A `tells` or `uses` way is held to it through the coming to know it rests on (below), which may lie in an earlier stage of *x* at a later instant of world time. Two `learns` sources are not held to it. One whose effect holds `way` is an **explained learning**: the record says how *x* came to know what had not yet happened, a vision or a prophecy. Its `way` is an exception to the default that knowing follows the event. One with `from` is held to it through the teller instead, whose `tells` way rests on the teller's own coming to know, which has an origin where the telling comes ahead of *e* (Tellings ahead). Knowing stays factive: what is learned ahead must still happen.

An entity *x* may also know a **proposition** *p* ([AKASHA-2](../AKASHA-2/SPEC.md)), the `that` of a `learns` effect or of a `uses` entry. Which two are the same proposition is AKASHA-2's. A way *x* knows *p* is one of these, and counts in a stage of *x* as the way of an event with the same name does:

| way | record | point |
|---|---|---|
| `learns` | an event *l* with a `learns` effect of *x* that *p* without `ends` | the end of *l* |
| `tells` | an event *l* with a `learns` effect of someone that *p* whose `from` names *x* | the start of *l*, or a later one inside it (below) |
| `uses` | an event *u* whose `uses` has *x* that *p* | the start of *u*, or a later one inside it (below) |

Where an event *p* names (below) starts inside *l* or *u*, the point of a `tells` or `uses` way of *p* is the latest start of such an event. `participant` and `public` are ways of knowing events only. A `learns` way of *p* is a source; `tells` and `uses` ways only say that *x* knew *p* by then. A **stop** of *x* knowing *p* is the end of an event with a `learns` effect of *x* that *p* with `ends`, or the lapse of a `learns` effect of *x* that *p* with `lasts`, where it happens ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)), and counts in the stage its effect's reference means.

A `did` whose `event` is *e*, in any of its forms, is a `did` **of** *e*, and so is an `in` that holds one: what happened in another course is known there by whoever knows the event. Knowing an event is knowing each `did` of it that is true (Knowledge in one history), so a stop of *x* knowing a `did` of *e* that an effect with `ends` gives is also a stop of *x* knowing *e*, at the same point, and a lapse of one is not. A stop of *x* knowing *e* is no stop of *x* knowing a `did` of *e* by itself (below) ([proof/PROOF.md](proof/PROOF.md#4-knowing-an-event-gives-each-true-did-of-it-and-forgetting-one-leaves-only-what-was-learned-by-itself)). Akasha derives no other proposition from one that is known: knowing *p* is not knowing what *p* entails. Nor is knowing an event knowing what was said in it: a `says` of *e* ([AKASHA-2](../AKASHA-2/SPEC.md#propositions)) is not a `did` of it, as what its effects changed is not, so one who took part and tells what was said there with no source of knowing that `says` raises the source question (Open questions). A `did` with a role is not the `did` without it, and `located` in a room is not `located` in the house around it, so knowing asked in another form than the one recorded is what the records leave of that form, usually `open`.

Knowing is factive. A `learns` effect that *p* without `ends`, and a `uses` entry that *p*, **assert** *p* as a statement does ([AKASHA-2](../AKASHA-2/SPEC.md#facts)), in each branch their event holds in that has a stage of *x*: only the histories in which *p* is `true` remain, and a batch that leaves none refuses at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md). Learning something false is a `believes` ([AKASHA-2](../AKASHA-2/SPEC.md#claims)).

The events a proposition **names** are those whose ids it holds, itself or in a proposition inside it, as the `event` of a `did`, `knows` or `says`, a `stage`, the `a` or `b` of a `precedes`, or an anchor, alone or inside a time ([AKASHA-8](../AKASHA-8/SPEC.md)). No source of a proposition comes before what the proposition names: every source of *x* knowing *p* puts its point no earlier than the start of each event *p* names. This is a time constraint of the record that gives the source, as for events, with the same two `learns` sources free of it, and a `tells` or `uses` way of *p* is held to it through the coming to know it rests on. A proposition that names no event, such as one placed by dates alone, has no such bound.

In a world with branches ([AKASHA-9](../AKASHA-9/SPEC.md)), the ways and stops of knowing in a branch are those the records holding there give, and a `learns` of an event that holds only in other branches is a way of knowing it in the learner's branch. A stage also knows by the ways of its predecessors in other branches, as [AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches) gives.

### Tellings ahead

A `learns` source with `from` and without `way` is **told ahead** of *e* where its point lies before the start of *e*, and one of a proposition where its point lies before the start of some event the proposition names. Those told ahead do not begin in one another. A history puts the tellings of what is known, each once for each branch its event holds in, in an order, and the `tells` way of a learning told ahead rests in each of those branches on one of these, at or before it in the teller's personal order:

- a source of the teller's knowing it that is not told ahead: an explained learning, or one whose point is not before the start of *e*, or of any event the proposition names;
- a source told ahead whose telling comes earlier in the order;
- a stop of the teller's knowing it;
- an instant at which the teller came to know it through no recorded way, in a stage of the teller that holds it and not before the start of *e*, or of any event the proposition names: one a history gives before the first change (Knowledge in one history), or one after it, which changes no knowing, as coming to know again may be unrecorded too;
- for a `did` of an event, any source or stop of the teller's knowing the event.

This is a time constraint of the record that holds the learning. Followed back from teller to teller, a learning told ahead so leads out of the tellings ([proof/PROOF.md](proof/PROOF.md#5-tellings-ahead-have-an-order-exactly-where-each-leads-back-to-a-beginning)): to an explained learning, to one who had lived to the event, or to one whose knowing a record had stopped. A ring of tellings that leads to none of them, two who tell each other the same thing to come in one event, or a traveller who tells a younger self only what the younger self was told, has no such order, and a batch that leaves no history refuses at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md).

### Knowledge in one history

Knowing is a fluent of *x* and *e*, held by the rule [AKASHA-5](../AKASHA-5/SPEC.md#fluents) gives fluents, in *x*'s personal order: *at or before* and *after* below compare personal times, of each way and stop in the stage it counts in, and of an instant *t* in the stage the reference to *x* means there. So a later stage knows what an earlier stage came to know, with no stop between, whatever their order in world time ([proof/PROOF.md](proof/PROOF.md#2-a-later-stage-knows-what-an-earlier-one-came-to-know-with-no-stop-between)). Its **changes** are recorded: the point of each source of *x* knowing *e* is a start, and each stop of *x* knowing *e* is a stop. No change is assumed: without a recorded stop or a lapse, knowing goes on, and coming to know it again is another source.

Before the first change in the past of a stage ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)), a history gives the value there ([AKASHA-2](../AKASHA-2/SPEC.md#truth)): for each stage of *x*, one instant the stage holds at which *x* came to know *e* there through no recorded way, or none. Where a `tells` or `uses` way of *x* knowing *e* lies before the first change in the past of its stage, it gives one at or before the way, in the way's stage or an earlier one. In a branch *e* does not hold in, it gives none to the stages read there, and one who came from another branch keeps along her predecessors those given there ([AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches)). No such instant is before the start of *e* in world time.

In one history, `{"knows": {"entity": x, "event": e, "at": a}}` at an instant *t* is

- `true` when *x* has a start at or before *t*, and no stop after that start and at or before *t*;
- `false` when *x* has a stop at or before *t*, and no start after that stop and at or before *t*;
- otherwise, where the past of the stage has no change at or before *t*, `true` when an instant the history gives, in its stage, is at or before *t*, and `false` when there is none. An instant counts for its own stage and those that continue it, as a change does.

A start and a stop at the same personal time leave it stopped.

Where *a* is an anchor, *t* is its point. Where *a* is a time, the proposition takes its value from the instants the time allows, as [AKASHA-8](../AKASHA-8/SPEC.md) gives.

So a statement that *x* knows *e* leaves only the histories in which *x* knows *e* at its point, whether a way is recorded or not, and a statement `not knows` only those in which *x* does not ([AKASHA-2](../AKASHA-2/SPEC.md)): where its `at` is an anchor and the stage its `stage` names, if any, holds that anchor's point, every source of *x* knowing *e* in the past of the stage read there whose point is at or before the anchor's then has a stop of *x* knowing *e* at or after its point and at or before the anchor's, and so does every `tells` or `uses` way, in that stage or one it continues, that lies before the first change and at or before that point ([proof/PROOF.md](proof/PROOF.md#3-what-a-statement-of-knowing-or-of-not-knowing-leaves)). A statement that *x* does not know there an event *x* surely came to know in that past, with no stop between, leaves no history.

Knowing a proposition *p* is a fluent of *x* and *p* beside the knowing of events, held by the same rule in *x*'s personal order. Its changes are recorded: the point of each `learns` way of *x* knowing *p* is a start, and each stop of *x* knowing *p* is a stop. Before the first change in the past of a stage, a history gives for each stage of *x* one instant the stage holds at which *x* came to know *p* there through no recorded way, or none, and one at or before each `tells` or `uses` way of *x* knowing *p* that lies before that change, as for an event. It gives none where *p* is `false` in that history. No such instant is before the start of any event *p* names in world time.

In one history, `{"knows": {"entity": x, "that": p, "at": a}}` at an instant *t* is `true` when *p* is `true` and either *x* knows at *t* an event of which *p* is a `did`, or the fluent of *x* and *p*, read by the three clauses above with its own changes and instants, is `true` at *t*. Otherwise it is `false`. *a* is read as for an event. So a statement `not knows` that *p* leaves only the histories in which *x* does not know *p* at its point, and so, where *p* is `true`, does not know there the event *p* is a `did` of.

### Open questions

Akasha lists, among what the records leave open:

- each entity and event for which the entity tells *e* or acts on it, and no source of the entity's knowing *e* has its point, in every history, at or before that telling or acting in the entity's personal order with no stop of the entity's knowing *e* at or after that point and at or before the telling or acting: "how did *x* come to know *e*?";
- each entity and proposition *p* for which the entity tells *p* or acts on it, and no source of the entity's knowing *p* has its point, in every history, at or before that telling or acting in the entity's personal order with no stop of the entity's knowing *p* at or after that point and at or before the telling or acting, nor, where *p* is a `did` of an event *e*, a source of the entity's knowing *e* placed the same way with no stop of its knowing *e* between: "how did *x* come to know that *p*?".

A telling through an event selector tells each event the selector picks in some history, and "in every history" above is then in every history in which the selector picks that event. The list is derived from the records, and [AKASHA-6](../AKASHA-6/SPEC.md#open-questions) writes it. An entry of either kind is emptied by adding, for each telling and acting it lists, a source that in every history lies at or before it with no stop between. One who tells or acts and has no entry surely knows there ([proof/PROOF.md](proof/PROOF.md#7-who-is-not-asked-how-they-came-to-know-surely-knows)).

## Interactions

Truth across histories, claims and statements are [AKASHA-2](../AKASHA-2/SPEC.md), whose `knows` this spec gives meaning in one history. Knowing across branches is [AKASHA-9](../AKASHA-9/SPEC.md). Points, stages, the stage a reference means and personal order are [AKASHA-8](../AKASHA-8/SPEC.md). The fluent rule knowing follows is [AKASHA-5](../AKASHA-5/SPEC.md). The phases of a batch are [AKASHA-1](../AKASHA-1/SPEC.md). Where an entity is, and the place of an event and of each participant in it, are [AKASHA-11](../AKASHA-11/SPEC.md).

## Alternatives considered

**Closed-world knowledge: no recorded source means the entity does not know.** It refuses what is only unrecorded, which is not a contradiction, and it turns every answer that gives only the last step into a refusal and a new question.

**Acting on knowledge and telling it as checks that need a source.** The same closed world, applied at the checks phase. Treating them as ways of knowing keeps what the author said and moves the missing link to the open list, where the author can fill it when they care to.

**Knowing that never ends.** An earlier draft held that knowing, once come to, does not end, so a history gave each entity and event one instant of coming to know. A narrator who forgot his own night then cannot be written, and a relation fluent standing in for memory needs an effect for each forgotten event and silently fails where one is missed.

**A separate `forgets` effect.** Forgetting is not a concept of Akasha's, only the stop of a state. A `learns` effect with `ends` stops knowing as `relation` effects with `ends` stop their fluents, and the cause stays the event's own.

**Knowing may end without a record.** Every `knows` after learning would then be `open`, which turns the knowledge checks off: no statement could ever say that a character surely knew.

**Open after a stop, since an unrecorded way could restart it.** It is the open world before the first change, carried past a stop. It would make a recorded stop say nothing a statement could not: a `not knows` statement alone would settle the same answer, and the stop would only allow it. After a recorded change the latest recorded change decides, as for every fluent.

**Knowing an event in parts**, a `learns` of an event `without` its participants. It says who left the lantern, and not that the stranger is her husband or what the child's name is, and each later part of an event, where, when or what it changed, would need a mark of its own.

**Knowing as a true belief**: `knows` that *p* where the entity holds a `believes` claim of *p* and *p* is true. It needs no new effect, but a claim never refuses, so a learning that contradicts the canon would pass, such as a witness recorded as learning that the owner went to the shed where the records say another man went. Telling and the source question also belong to learning, not to believing.

**Foreknowledge as belief.** A seer's vision recorded as a `believes` claim is not factive: a vision that comes true and one that does not read alike, nothing refuses a vision the canon contradicts, and the seer's telling of it raises the source question with no answer. `way` already frees a record from the causal structure of the world, a move from the routes, and frees a learning from the order of events the same way.

**Every `learns` held to the order, the told one's included.** A king told the seer's vision on day 1 of a fall on day 30 would need a `way` of his own, saying again what the teller's record says. The telling is held through the teller, as it already is for the teller's `tells` way.

**Tellings that begin in one another.** Each of two who tell each other of a fall on day 30, on day 1, has a source before each telling, so the rule that a `tells` way rests on a coming to know holds of each alone, and both know the fall ahead though no record says how either came to. That the default gives way only to a record's `way` would then hold of one telling and fail of two. A closed loop is still a story: one learning of the ring with `way`, at or before the telling that rests on it, says that the knowing has no beginning, and the ring stands.

**Every telling ahead led back to an explained learning alone.** A traveller who lived through the fall and went back knew it by living it, and one who saw it and forgot is asked how they came to know again (Open questions). Neither is surely a contradiction.

**Knowing what follows**, closure of knowing under consequence. Akasha would need inference over every form of proposition, and a knower would know everything their knowledge entails, the opposite of what a mystery needs.

**A telling known from its event's start, whatever it tells.** A feast recorded as one event, at which a glass breaks and a guest tells of it, would have her know of the glass before it broke, and be refused. The feast would have to be cut in two where nothing in it is.

**A telling known at some instant of its event, which a history picks.** It asks the least of the one who tells, but says of no guest that she knew a thing when she came, though she told of it that evening and nothing else is recorded, and every such question would be `open`.

**`that` only for `did`.** It covers who did a thing and makes a case of one form, and leaves a relation and a name. Propositions are already the language of claims and statements.

## Notes

**Note.** Whether a character recognised someone or knows a person by face has no form yet. One seen without knowing it can be recorded as concerned and not present, and recognising him as acting on what one knew of him.

**Note.** A `tells` or `uses` way after a stop, with no source after the stop, is accepted and raises the source question, though `knows` is `false` there in every history: a missing way of coming to know again is unrecorded, not contradictory. A statement that the entity knows the event there leaves no history, because the stop is the latest recorded change.

**Note.** On one line of stages the earliest of the instants a history gives decides, so one instant would say as much. The proof is in [proof/PROOF.md](proof/PROOF.md#6-on-one-line-one-unrecorded-instant-says-as-much-as-one-for-each-stage). After a split it would not: neither body is on the other's line, so what the one came to know unrecorded the other does not know, and two bodies who each act on what they lived through need one each. Nor would it in a branch where an entity still lives on as it arrives from another: the one who stayed and the one who came are on two lines there.

**Note.** A stop makes knowing hold in more than one region of the points, and an event selector's `place` and `during` pick events by where they lie. A statement that reads either is a disjunction whose cost the Notes of [AKASHA-8](../AKASHA-8/SPEC.md) give.

**Note.** Something found without knowing who did it is a `learns` that `{"did": {"event": "ev_lantern"}}`, the event having happened, in the event of the finding. It keeps one event where it would otherwise be split in two.

**Note.** A witness who does not see who did it has an entry with `"knows": false` in the event and a `learns` that `{"did": {"event": e}}` in the same event. Taking one person for another is a `believes` of `{"did": {"entity": "owner", "event": e}}` beside it, a claim that comes out `false`.

**Note.** Who someone is is a `did` with its role, such as `{"did": {"entity": "young_man", "event": "ev_wedding", "role": "groom"}}`, or a `relation` fluent at an anchor. A secret fact is an `attribute` fluent at an anchor, or the event of telling it, such as a child's name. Either works: the fluent is known as a proposition, the telling as an event.

**Note.** One who forgets who left the lantern has a stop of knowing `{"did": {"entity": "x", "event": "ev_lantern"}}`, which is a stop of knowing the leaving as well. If they still know that it happened, a `learns` that `{"did": {"event": "ev_lantern"}}` in the same event says so, and its start and the stop of the event lie at the same point.

**Note.** One who forgets an event no longer knows it, and may still know some part of it by itself, as one who has forgotten a night may have been told that he was there: what the records leave of that is `open`, and where a record has him learn or use the part by itself, it goes on. A night wholly forgotten is written with a stop of each part that is to be surely gone.

**Note.** A `public` event is known whole, who took part included. Where everyone knows that something happened and not who did it, the hidden act is an event of its own, as a lantern is hung before the festival it draws everyone to. A public event with a hidden participant has no other form.

**Note.** Taking part is a way of knowing unless the entry says `"knows": false`: a default the records override where they say otherwise. A woman asleep in a burning house does not know the fire has started, and a child of one at his father's parting never knew his father's face. Each could be said only with a stop of knowing at a later event that had nothing to do with it.

**Note.** A participant is present over its entry's presence: one who sits down in the middle of a game has an entry with `from`, and one who leaves a meeting for an hour and comes back has two entries, the first with `to` and the second with `from`. Knowing the event is still knowing it whole, who took part included, so one who comes late knows who left before she came. Where that is wrong for the story, her entry has `"knows": false` and a `learns` that what she saw, as for a witness who does not see who did it (above).

**Note.** A `public` event is a way of knowing only in the branches it holds in. A flood that drowns a girl in one course is public there, and her mother knows it in that course and not in the other, where it never happened, with no statement written.
