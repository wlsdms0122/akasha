# AKASHA-2: Facts, claims and statements

Status: draft

## Summary

The canon is written from the omniscient view, so it separates what is so from what someone holds to be so. Records state facts. A claim is a proposition an entity says or believes; it is never refused, and its truth is computed. A statement is a proposition the canon itself asserts, so only the histories in which it holds remain, and a change that leaves none is refused. Propositions read the records, what was said and believed among them, and can speak of everyone at once: "nobody but these two knows". Truth is one of three values, decided by one principle: a proposition is true when it holds in every history the records allow, false when it holds in none, and open otherwise. Where the world's history runs more than one course, truth is taken in each.

## Motivation

A world's history runs on people being wrong. Rina sees Osric through a door and believes it was Orban. Orban says he was at Grass, and he was. Kael accuses the wrong man in a letter. If these went in as facts, the canon would contradict itself where the history is exactly as the author meant. If they went in as free text, nothing would follow them when the author changes the history: where a twist gives the deed to another man, every structured claim turns truth on its own, and every claim kept as text has to be mended by hand.

The author also fixes things that must stay true while the rest moves, such as "Kael knows nothing about the poisoning at the funeral". Kept as text, that sentence is broken by a later revision without a word. A statement makes such a sentence part of the canon.

What people say of a world is not only who did what. It is that nobody knows, that she believed it for a month, that in the other course of the years the well was never dug, and each of these is said of an instant or of every instant in a stretch. So a proposition can speak of everyone, of another branch and of a time, and the one reading gives its truth wherever it stands: in a claim, in a statement or in a question.

## Rules

### Propositions

A proposition is one of these JSON forms:

| form | holds when |
|---|---|
| `{"did": {"entity"?, "stage"?, "event", "role"?}}` | with `entity`, an entry of the event's `participants` has the entity, in that role if one is given, and means that stage if one is given, or, for an event with `others`, the history has the entity take part so beyond its entries (Truth); without it, the event happened, the event calculus's *Happens* |
| `{"says": {"entity", "stage"?, "that", "event"}}` | the event has a `says` effect of the entity, meaning that stage if one is given, whose claim is the same proposition as `that` (below) |
| `{"knows": {"entity"?, "stage"?, "event" \| "that", "at", "except"?}}` | the entity knows at `at` the event `event`, or the proposition `that` ([AKASHA-4](../AKASHA-4/SPEC.md)); without `entity`, some entity does (below) |
| `{"believes": {"entity"?, "stage"?, "that", "at", "except"?}}` | the entity believes `that` at `at` ([Claims](#claims)); without `entity`, some entity does (below) |
| `{"located": {"entity", "stage"?, "place", "at"}}` | at `at` the entity is at the place or inside it |
| `{"exists": {"entity", "stage"?, "at"}}` | the reference to the entity means at `at` a stage that holds it ([AKASHA-8](../AKASHA-8/SPEC.md#time-in-propositions)) |
| `{"age": {"entity", "stage"?, "value", "at", "calendar"?}}` | the entity's age at `at` is `value`, an integer |
| `{"lived": {"entity", "stage"?, "from", "to", "value"}}` | `value`, a span, is how much of its own time the entity lives from the anchor `from` to the anchor `to` |
| `{"elapsed": {"from", "to", "value"}}` | `value`, a span, is how far the anchor `to` lies from the anchor `from` |
| `{"precedes": {"a", "b"}}` | the event `a` ends no later than the event `b` starts: Allen's *before* or *meets* where both last |
| `{"when": {"point", "time"}}` | the anchor `point` lies where the time places a point ("today is the first day of the colony's year 50") |
| `{"fluent": <fluent>, "stage"?, "at"}` | the fluent ([AKASHA-5](../AKASHA-5/SPEC.md)) holds at `at` |
| `{"not": proposition}` | the inner proposition does not hold |
| `{"in": <branch id>, "holds": proposition}` | the inner proposition holds in that branch ([AKASHA-9](../AKASHA-9/SPEC.md)), read at the same instants, as hybrid logic's @ |
| `{"text": <string>, "truth"?: true \| false}` | it is the author's word; Akasha does not evaluate it |

Every `role` is a string, every `truth` a JSON boolean, and every `at` an anchor or a time. Anchors and times, what a proposition whose `at` is a time means, and what age, lived, elapsed and precedes mean in one history, are [AKASHA-8](../AKASHA-8/SPEC.md). Spans are [AKASHA-3](../AKASHA-3/SPEC.md).

The entity of a `knows`, `believes`, `located`, `exists`, `age`, `lived` or `fluent` proposition, the `entity` of an `attribute` fluent or the `a` of a `relation` fluent, is a reference to one of its stages, read at each instant the proposition is read at ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)). `stage`, an event id, names the stage the start in that event begins; without it, the reference means a stage that holds the instant, as the history picks. A `did` without `stage` holds when any stage of the entity takes part, and a `says` without `stage` when any stage of it says so. A `did` with `stage` or `role` and no `entity` refuses at the shape phase of [AKASHA-1](../AKASHA-1/SPEC.md). A `knows` holds exactly one of `event` and `that`. The proposition of a `that` is read as it reads on its own, at its own `at` and with its own references, whatever the `at` of the `knows` or `believes` that holds it.

A `knows` or `believes` without `entity` speaks of every entity of the world. In one history it is `true` at an instant when, for some entity, the same proposition with that entity as its `entity` is `true` there, read in some stage of the entity that holds the instant, whichever of them a reference to it without `stage` means there ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)), and `false` otherwise: of a traveller and her younger self in one room, either may be the one who knows. `except`, an array of entity ids, at least one and each once, leaves those entities out, in every stage. Every entity counts, places and things included: whether a place or a thing can know or believe is the world's law, not Akasha's. A `knows` or `believes` with `entity` and `except`, or with `stage` and no `entity`, refuses at the shape phase.

Some values in a proposition have a shorter form that says the same. Two propositions are the **same** when they are equal ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) once each of these is written out:

- an anchor that is an event id alone, as `{"event", "point"}` with the point it names there ([AKASHA-8](../AKASHA-8/SPEC.md#points));
- a time that is one form, as an array of that form;
- the parts of a part list that are one name, as an array of that name.

So `"at": "ev_fire"` and `"at": {"event": "ev_fire", "point": "start"}` make one proposition, and a belief that begins under the one ends under the other. Nothing else is read into them. Two written in different forms are two propositions even where they hold in the same histories. So are two that give an array in another order, and two `age` of which one names the reference calendar and the other names none, as the second follows whichever calendar is the reference one. Two event selectors ([AKASHA-5](../AKASHA-5/SPEC.md#effects)) are the same by the same rule.

### Truth

In one history a proposition is `true` or `false`. A history ([AKASHA-8](../AKASHA-8/SPEC.md)) gives every point an instant, and it also fixes everything else the records leave open that a proposition reads:

- for each stage of an entity and each event or proposition, before the first recorded change of knowing it in the stage's past ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)), the instant the stage came to know it through no recorded way, or that it did not, which for a proposition `false` in the history is always that it did not ([AKASHA-4](../AKASHA-4/SPEC.md));
- where each entity is, wherever its stays do not decide it: at a place of the world that exists then, or somewhere no record names ([AKASHA-11](../AKASHA-11/SPEC.md));
- for each stage of an entity and each proposition, before the first recorded change of believing it in the stage's past, the instant the stage came to believe it through no recorded way, or that it did not ([Claims](#claims));
- each fluent's value before its first change ([AKASHA-5](../AKASHA-5/SPEC.md));
- for each reference to an entity without `stage` in an event that more than one stage can mean, which one it means; for each entity and each instant, which of its stages that hold the instant a reference to it without `stage` read there means, one stage for every proposition read at that instant; where none holds it, which of the stages a reference may read out of world time it reads, alike; for each stop without `stage`, the stage it belongs to ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time));
- each entity's personal time where the records leave it free: its origin where its first stage has no recorded start, how much it lives over each lived stretch and from each stop to the start continuing it, and its course inside each lived stretch ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time));
- for each effect with `lasts`, the length its span lasts from the effect's start to its lapse ([AKASHA-5](../AKASHA-5/SPEC.md#lapses));
- for each event with `others` and each entity, whether the entity took part in it beyond its participant entries, in which of the stages none of these means and in which roles, any or none. A stage may take part only where it holds an instant of the event at which `located` of it at the event's place, where the event has one, is `true` ([AKASHA-11](../AKASHA-11/SPEC.md#whereabouts-in-one-history));
- the value of each `text` proposition without `truth`, the same for every such proposition with the same string read in the same branch.

In a world with branches ([AKASHA-9](../AKASHA-9/SPEC.md)) a proposition is read in a branch: over the records that hold there, the stages read there, and what the history fixes there. `did` of an event that does not hold in the branch is `false` there, with or without `entity`, and so is `says` of it. An `in` reads its inner proposition in the branch it names instead, at the same instants, with what the same history fixes in that branch.

Each is held to the records as the spec it names gives. What a history fixes beyond the records is not a record: it is no way of knowing, no stay and no change of a fluent, so a coming to know it gives closes no `source` question ([AKASHA-6](../AKASHA-6/SPEC.md#open-questions)), and a position it gives is no stay a check compares ([AKASHA-11](../AKASHA-11/SPEC.md#checks)). `not` swaps `true` and `false`. A `text` proposition with `truth` has, in every history, the value its `truth` field gives, a JSON boolean and not a truth across histories.

Across the histories the records allow, the truth of a proposition is `true`, `false` or `open`.

- `true` when it is true in every one.
- `false` when it is false in every one.
- `open` otherwise: indeterminate, as supervaluation over the histories calls it.

Deciding a truth can take work that grows exponentially with the time constraints the records leave with more than one way to hold, so an implementation bounds the work it spends on one, by the resource limits of the command that asks ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)). Where it stops before it decides, the truth it gives is `undecided`, a solver's `unknown`, and the output it is in says it reached a limit; an implementation may also leave a truth `undecided` where it does not stop, as where it cannot read the proposition in time. It gives `true` only where it has found that no history the records allow has the proposition false, `false` only where it has found that none has it true, and `open` only where it has found one of each. To have found a history is to hold a placement of every point that meets every time constraint; bounds that no such placement is known to meet are not one. The time phase ([AKASHA-1](../AKASHA-1/SPEC.md#validation)) is bounded alike: it refuses a batch only where it has found that the records allow no history, and accepts it otherwise, whether or not it has found one.

In JSON a truth is written as the string `"true"`, `"false"`, `"open"` or `"undecided"`. In a world with branches a truth is of a branch: a proposition's truth in a branch is taken across the histories of that branch.

**Note.** Fewer time constraints allow more histories, never fewer. So where the time constraints of the records near a proposition allow no history in which it is false, those of the whole world allow none either, and it is `true` ([proof/PROOF.md](proof/PROOF.md#3-a-truth-over-some-of-the-time-constraints-is-the-truth-in-the-world)); an implementation that stops on the whole world can decide the truth over the time constraints of a subset of its records, and over larger subsets where a smaller one does not decide it. Only a search over the whole world finds that a history has it false, so `open` is not found this way.

**Note.** The histories the records allow differ in when things happened, within the windows the time constraints leave, and in what else the records leave open (above). They do not differ in who took part in an event without `others`: its participants are recorded whole, so `did` without `stage` is never `open` for such an event that exists. An event with `others` lists some of those present, and of anyone else, another stage of one it lists among them, each history says whether they took part, where they could have been there: such a `did` is `open` where nothing else the records say settles it, as a statement does, and `false` for one who could not. Nor do they differ in what was said at it: its effects are recorded whole too, so neither is `says` without `stage`. Which stage took part may differ, where an entry without `stage` could mean more than one, and a `did` with `stage` may then be `open`.

### Facts

What a record says is a fact, and is true by being recorded, but for two: the proposition of a `says`, `believes` or `learns` effect or of a `uses` entry, and that of a statement. The proposition a `learns` effect or a `uses` entry **asserts**, as [AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing) gives, is a fact as well, and narrows the histories as a statement's proposition does (Statements).

### Claims

A claim is the proposition in a `says` effect, or a `believes` effect without `ends`, of an event: the entity said it, or came to believe it, at that event. A claim is named `<event id>/<n>`, where *n* is the index of its effect in the event's `effects`, from 0, written in decimal without leading zeros. A claim is named by where it stands: a batch that reorders an event's effects replaces the record, and the impact ([AKASHA-1](../AKASHA-1/SPEC.md)) compares each name with the claim that holds it before and the one that holds it after. A claim never refuses a batch, whatever its truth. Akasha answers the truth of every claim against the current world, in each branch its event holds in.

A `believes` effect with `"ends": true` holds no claim. It stops, at the end of its event, the belief of each claim of its entity's `believes` effects that is the same proposition as its own ([Propositions](#propositions)). In one history, an entity holds a `believes` claim from the end of the claim's event until the end of the first event that stops it and ends no earlier, in the entity's personal order ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time)); a stop at the same instant gives it up there, and where several stops are first at one personal time, each gives it up. The lapse of a `believes` effect with `lasts` ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)), where it happens, gives up there each claim of its entity that is the same proposition as the effect's own, as the end of an event that stops them does. Believing it again is another `believes` effect, and another claim. Whether a claim is held is no part of its truth: one given up is still answered, by its proposition alone.

**Believing** a proposition *p* is a fluent of an entity *x* and *p*, read in *x*'s personal order by the three clauses that give knowing in one history ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)), over the changes by which *x* holds its claims: the end of each event with a `believes` effect of *x* without `ends` whose claim is the same proposition as *p* is a start, and the end of each event with such an effect with `ends` is a stop, each in the stage the effect's reference means, and so is the lapse of each such effect with `lasts`, where it happens ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)). Before the first change in its past, a history gives for each stage of *x* one instant the stage holds at which *x* came to believe *p* there through no recorded way, or none ([Truth](#truth)). Believing has no bound in time and is not factive: such an instant may lie before an event *p* names ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)), and *p* may be `false`, as people believe prophecies and lies. In one history `{"believes": {"entity": x, "that": p, "at": a}}` has at an instant the value of that fluent there, *a* read as for `knows`. In a world with branches a reading believes along its predecessors as it knows ([AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches)).

Akasha derives no belief from knowing and no knowing from belief: `believes` reads `believes` effects, and `knows` the ways of knowing.

### Statements

A statement is a record the canon asserts:

| field | value |
|---|---|
| `type` | `"statement"` |
| `id` | the record's id |
| `holds` | a proposition |
| `branches` | optional array of branch ids, at least one and each once: the branches the statement holds in ([AKASHA-9](../AKASHA-9/SPEC.md)) |

The histories the records allow are those in which every statement's proposition is `true`, in each branch the statement holds in, and every asserted proposition (Facts) is `true`, in each branch its event holds in. A statement therefore narrows the history like any other record: "Kael knows nothing of the poisoning at the funeral" leaves only the histories in which Kael does not know of it when the funeral begins, so whatever way he learned of it by then, in his personal order ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time)), a record has him stop knowing it by then. A batch that leaves no history refuses at the time phase of [AKASHA-1](../AKASHA-1/SPEC.md), and the minimal conflicting set it names may include the statement. So a statement is always `true` in the branches it holds in, and there a claim of the same proposition is `true` and one of its `not` is `false`.

A statement over everyone is one record. "Nobody but Osric and Mara knows who poisoned the well, until the funeral" is

```
{"not": {"knows": {"that": {"did": {"entity": "osric", "event": "ev_poisoning"}},
                   "at": [{"after": "ev_poisoning"}, {"before": "ev_funeral"}],
                   "except": ["mara", "osric"]}}}
```

A proposition whose `at` is a time is `true` when it is `true` at some instant the time allows ([AKASHA-8](../AKASHA-8/SPEC.md#time-in-propositions)), so this `not` is `true` when no entity but those two knows it at any instant of the window. It leaves only the histories in which no other entity knows it inside the window, and a recorded learning by which someone else knows it at an instant of the window in every history refuses at the time phase. No outsider is listed, and no statement is moved forward as world time goes on. The same form makes a line such as "nobody knows" or "only three know her name" a claim whose truth is computed.

## Interactions

Batches, their phases and the impact are [AKASHA-1](../AKASHA-1/SPEC.md). What holds in a branch, and the histories of a branch, are [AKASHA-9](../AKASHA-9/SPEC.md).

## Alternatives considered

**Claims as facts with a flag for lies.** Whoever writes the records would have to decide truth when recording, and every revision would leave stale flags. Computing truth puts the decision where the facts are.

**Two truth values across histories, with what the records leave open as false.** A history that is still being written leaves most things open. Calling them false would make every statement the records do not yet decide a contradiction and every such claim a lie. Each history gives them a value, and the truth across histories keeps them open.

**A third value within a history, settled by statements.** A history could leave `unknown` what the records do not decide, and a statement could make its proposition `true` within the histories it allows. Two statements could then each be `unknown` alone and together settle one thing both ways: a proposition and its `not`, two ages or two places far apart at one point, two values of one attribute. Refusing such a pair needs a rule for each form that holds one value at a time, saying which pairs clash, and every new form would need its own. A history that fixes everything makes such a pair leave no history, as any contradiction does.

**Statements checked, not asserted.** A statement could be evaluated like a claim, refusing when `false` and accepted when `open`. Then a statement the other records do not yet decide would protect nothing: it would be open, and a batch that kept it open would be accepted however close it moved the history to breaking it. Asserting it keeps every allowed history true to it. A revision that moves Kael's learning before the funeral then refuses, and names the statement.

**A claim named by its content, or by an id of its own.** Naming a claim by its effect's kind, entity and proposition would keep its name through a reordering, but two equal claims in one event would share it; an id field on `says` and `believes` would be one more thing for whoever writes records to keep unique. A claim's index is given by the record, and a reordering shows in the impact as the names whose claims changed truth.

**A lie test.** A claim could be marked a lie when it is false and its entity knows the event that makes it false. It flags honest mistakes along with the lies: a character who took one man for another, and one who no longer knew what he had done. What a reader calls a lie rests on more than the records hold.

**A reference without `stage` meaning the first stage, or refused where several stages can hold it.** The first stage would read a line about a traveller of 41 as one about the girl of 9 she meets, a choice the author did not make, read without a word. Refusing asks for a stage to be named where the author said only the person, and refuses every reference after a departure whose return is not recorded yet. A pick in each history keeps what the author did not decide `open`, as every other undecided thing is.

**A pick of its own for each proposition.** Each proposition that names no stage could pick for itself, equal ones alike. Then "she is 5 at noon" and "she is 12 at noon" both hold of a traveller who meets herself, each of another of her, and two lines that contradict each other of anyone else are accepted without a word. Nor do two lines join: "she is 5 at noon" and "she is hungry at noon" would leave open whether the girl of 5 is the hungry one. One pick at an instant reads her name there as one of her, whatever is said, and `stage` says the other.

**A claim about another branch read in the speaker's own.** A woman who has crossed says in one course, truly, that the water never rose in the other, and a reporter writes what happened there. Read in the course they speak in, every such line is false, while `when` of the same event is true, since points are of the one clock. Truth in a named branch is computed, so it is a form, `in`, and not a convention of whoever writes the records.

**One `claims` proposition for `says` and `believes`.** A lie is said and not believed, so the two answers differ.

**Belief from knowing**, knowing *p* being believing it. It is true of the attitudes, but Akasha does not reason for the character, and a `believes` that comes out `true` is how the records say "she believed it, rightly".

**A closed-world record**, "from here on, everyone knows *p* only by recorded ways". It speaks of the records, not of the world, and holds no truth a claim can repeat; the statement over everyone says what the author meant as a fact the checks can hold.

**Statements only for numbers.** The first formats (v0, v1) let a manuscript's narration assert ages and elapsed time and nothing else. An author also fixes facts about knowledge, which no number expresses. One rule for every proposition keeps them the same.

**Participants open by default.** Every `did` of an entity not listed would be `open`, and what the checks rest on, that one not listed was not there, would need a `not did` of every other entity of the world. Most events are recorded whole; `others` marks the ones that are not.

**Someone unknown as an entity in the list.** A placeholder entity says that one more was there and not who, and it cannot later turn out to be one already recorded without rewriting every record that names it. `others` leaves who it was to the histories, and a statement or a new entry settles it.

## Notes

**Note.** `text` is the last resort. A text claim does not follow a change to the history, so an act is written as an event and referred to it with `did` wherever the act can be named. Its `truth` is the author's word, carried by whoever writes the record and computed by no one, so it does not change when the history does, and no impact report shows it going stale.

**Note.** `{"did": {"event": <id>}}` says that an event happened. In a world of one course it is `true` of every event, as recording the event says; it reads something only in a branch, where an event of another branch did not happen, and with `in` it says what happened in another course: "over there the water never rose", said in `na` by a woman from `ga`, is `{"in": "ga", "holds": {"not": {"did": {"event": "ev_flood"}}}}`.

**Note.** The canon, what an entity says, what it believes and what it knows are separate layers. "Doyun did it, Doyun no longer knows it, and Doyun believes he did not" holds without contradiction: his taking part, a stop of his knowing, and a `believes` claim that is `false`. Akasha lays the layers side by side and does not judge them. A false `says` beside a `believes` of the opposite that is `true` is what a reader calls a lie, and a false `says` beside a matching false `believes` a mistake. Naming either is interpretation, outside Akasha.

**Note.** A `knows` without `entity` counts places and things, so a claim that nobody else knows stays `open` in a world that says only, person by person, that each does not, where the world holds a place or a thing: it may still know by no recorded way. The statement over everyone (Statements) is the form that closes it.

**Note.** Truth over a set of histories, each of which fixes everything the records leave open, is the standard reading of a set of possible worlds: each history is one completion of what the records say, and a proposition's truth across them is its supervaluation (van Fraassen, "Singular terms, truth-value gaps, and free logic", 1966): `true` when it is true in every completion, `false` when false in every one, and `open` otherwise. A missing record is still no evidence: what the records leave open is `open` across histories, though each history gives it a value.
