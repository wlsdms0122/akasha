# AKASHA-6: Questions Akasha answers

Status: draft

## Summary

Whoever works with a world, an author or the person making a work from it, asks it questions: when could this have happened, how old was she then, did he know, where was she, is this line true, what is still undecided, where could this event go instead. This spec gives each question Akasha answers, what it takes and what its answer holds. Every answer is computed from the histories the records allow and never changes the world.

## Motivation

The rules of [AKASHA-1](../AKASHA-1/SPEC.md) to [AKASHA-5](../AKASHA-5/SPEC.md) say what is true in a world. They do not say what a reader of the world can ask, so two implementations would answer "when was the siege" one with a date and one with a range, or list the open questions in different orders. And those who work with a world ask a small fixed set of questions again and again: checking one scene means asking of every line in it, some hundred questions one by one where one question could take them all. The questions below are that set.

## Rules

### Answers

Every question is asked of the world as it stands, or of the copy a batch leaves, as for a dry run ([AKASHA-1](../AKASHA-1/SPEC.md)); a batch that refuses makes the question refuse with the batch's refusal. A question's input is a JSON object, and its answer is a JSON object, each of the form its row below gives.

A question whose input is not of its form, or that names an id the world does not hold, or one whose record is not of the type or kind its field requires, as at the reference phase ([AKASHA-5](../AKASHA-5/SPEC.md#fields)), refuses. An id in an input is of its form only under the grammar of [AKASHA-1](../AKASHA-1/SPEC.md#records). A `stage` in an input that names an event holding no start of the entity it goes with refuses as a record of another type does. In a world without a reference calendar, a date, a span, a part list or an `age` proposition in an input is not of its form. The refusal is:

```
{"refused": {"phase": "question", "reasons": [{"field": <JSON Pointer>, "problem": <problem>}, ...]}}
```

with one reason for each value at fault: `field` points to it within the input ([RFC 6901](https://www.rfc-editor.org/rfc/rfc6901)), and `problem` is `"missing"`, `"extra"` or `"form"`, as at the shape phase of [AKASHA-1](../AKASHA-1/SPEC.md), `"absent"` or `"mismatch"`, as at its reference phase, `"time"`, for marks no history can place (Marks), or `"unbounded"`, for a `fit` whose answer would hold stretches without end (below). `"time"` and `"unbounded"` are found only where the input has no other reason. Reasons are ordered by `field` and then `problem`, in ascending code point order. The ids inside a `truth` item are the exception: they are not looked up (Items).

Every answer but one is **exact**: it follows from the records by the rules of these specs, and two implementations give equal answers, but for a truth one of them gives as `"undecided"` ([AKASHA-2](../AKASHA-2/SPEC.md#truth)) and the instants a `fit` holds as undecided (Fit), which the other may have decided, and the stretches a `fit` cuts its instants into. Where an answer holds what is `"open"`, it holds what is `"undecided"` as well, with that truth. The answer of `search` is not exact: it ranks candidates by a method each implementation chooses, and it says so by holding `"exact": false` (Search). An answer, or a refusal, made where some of the work that made it stopped at a resource limit says so by holding `limits_reached`, the names of the limits that stopped it ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)): it is exact in what it decides, but a truth `"undecided"` in it may be one that raising those limits decides, its ranges, lengths and ages are outer bounds, a list read from where points may lie, such as the events `timeline` gives for a period, may hold more, and an order read from there, `order`'s `"open"` and that of `timeline`, may be one that raising those limits settles.

Ranges, lengths and ages are written as [AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages) gives, and a truth as [AKASHA-2](../AKASHA-2/SPEC.md) gives. The lapse of an effect with `lasts` ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)) is written, for one thing it stops, as `{"range": <range> | null, "truth": <truth>}`: `range` is the range of its point over the histories in which it has one, `null` where it has one in none, and `truth` is `"true"` where it happens for that thing in every history, `"false"` where it happens in none, and `"open"` otherwise, each read over the whole line of the stage its start counts in. A proposition that two records write in two forms is one ([AKASHA-2](../AKASHA-2/SPEC.md)), so an answer holds it once. Of the records whose holding it the entry is read from, such as the tellings and actings a `source` question lists, it is in the form of the one of the least id, in ascending code point order, and within that record in the form at the first JSON Pointer, compared token by token with array indexes as numbers. An impact writes it in the form of the world before where that world holds it. Every list in an answer is ordered by its entries' first field, or by the entries themselves where they are ids, in ascending code point order, unless its row says otherwise, and entries that order leaves together by their JSON text in the compact form of [AKASHA-7](../AKASHA-7/SPEC.md#text-forms), in the same way. A list of ids, or of entries, holds each one once, unless its row says otherwise, as for a list given as recorded or in the order asked. A string *contains* another when the other's code points occur in it in a row, compared exactly.

### Questions

| question | input | answer |
|---|---|---|
| `record` | `{"id": <id>}` | `{"record": <record>, "start"?: <range>, "end"?: <range>}`: the record, and for an event the ranges of its start and of its end |
| `find` | `{"text": <string>, "select"?: <select>}` | `{"ids": [<id>]}`: every record whose id, `name`, an alias, `summary` or `question` contains the text, of those `select` picks ([Selection](#selection)) |
| `search` | `{"text": <string>, "select"?: <select>}` | `{"exact": false, "hits": [{"id": <id>, "score": <number>}]}`: records ranked by how well their text matches the input's, of those `select` picks, best first (below) |
| `timeline` | `{"select": <select>}`, which `timeline` alone must hold | `{"events": [{"id": <id>, "range": <range>}]}`: every event `select` picks, each with the event's range, in the order of their starts ([Timeline](#timeline)) |
| `between` | `{"from": <anchor>, "to": <anchor>}` | a length: from the point `from` names to the point `to` names |
| `order` | `{"a": <event id>, "b": <event id>}` | `{"order": "before" \| "after" \| "open"}`: the order of `a` and `b` ([AKASHA-1](../AKASHA-1/SPEC.md)) |
| `age` | `{"entity": <entity id>, "stage"?: <event id>, "at": <anchor or time>}` | `{"ages": <ages> \| null}`: the entity's ages at `at`, in the stage `stage` names or else in the stage a reference without it means there ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)), `null` where it has none there |
| `stages` | `{"entity": <entity id>}` | `{"stages": [{"start": <id> \| null, "from": [<id>], "stops": [<id>], "lived": [<id>]}]}`: each stage of the entity ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)): the event of its start, `null` for a first stage whose start is not recorded, the events its start's `from` names in ascending code point order, none for a first stage, the events of the stops that belong to it in some history, and the events of its lived stretches in some history, ordered by `start` with `null` first. In a world with branches each entry also holds `from_branches`, for each event of its `from` in order the branch that event's stop is read in ([AKASHA-9](../AKASHA-9/SPEC.md#stages-across-branches)) |
| `who` | `{"event": <event id>, "at"?: <anchor or time>}` or `{"that": <proposition>, "at"?: <anchor or time>}` | with `event`, `{"participants": [...], "involves": [...], "knowers": [{"entity": <id>, "ways": [{"way": <way>, "event": <id>, "lasts"?: <span>, "lapse"?: <lapse>}], "stops": [<id>]}]}`: its `participants` and `involves` as recorded and in the record's order, empty where it has none, and each entity with a way of knowing it or a stop of knowing it in every history, with each way's name ([AKASHA-4](../AKASHA-4/SPEC.md)) and the event that gives it, ordered as that table and then by event, and the events that give each stop. A way or a stop is listed where it is one in every history, and an entity where at least one is listed. A `learns` way whose effect holds `lasts` holds that span or range of spans, as written, and the effect's lapse for knowing what the way is a way of knowing. With `that`, `{"knowers": [...]}` alone, of the same form: each entity with a way of knowing the proposition or a stop of knowing it in every history ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)), and, where the proposition is a `did` of an event and is not `"false"`, with a way of knowing that event or a stop of knowing it in every history. A way of knowing that event is listed under its own name with `"of": <event id>` beside `event`, after the ways of the same name and event without it, and the stops are those of the proposition and of that event. With `at`, `knowers` holds those who know it there, each with a `truth` ([Knowers at a time](#knowers-at-a-time)) |
| `where` | `{"entity": <entity id>, "stage"?: <event id>, "at": <anchor or time>}` | `{"places": [{"place": <id>, "truth": "true" \| "open", "stays": [<id>]}]}`: each place where the `located` proposition of the entity, with `stage` where given, is `"true"`, and each where it is `"open"` and a stay makes it `true` in some history, with the events of the stays that make it so |
| `truth` | `{"subset"?: [<id>], "grounds"?: <boolean>, "items": [{"label": <string>, "proposition": <proposition>}]}` | `{"items": [{"label": <string>, "truth": <truth> \| "not-in-canon", "grounds"?: <grounds>}]}`: each item's truth (below), in the order asked, over the records `subset` names where it is given, and, with `"grounds": true`, what decides it ([Grounds](#grounds)) |
| `changes` | `{"fluent": <fluent pattern>, "select"?: <select>}` | `{"changes": [{"event": <id>, "fluent": <fluent>, "change": "start" \| "stop", "range": <range>, "ages": <ages> \| null, "lived": <length> \| null, "lasts"?: <span>, "lapse"?: <lapse>}]}`: every effect that starts or stops a fluent the pattern matches, of those `select` picks (below) |
| `claims` | `{"entity"?: <entity id>, "select"?: <select>}` | `{"claims": [{"claim": <name>, "entity": <id>, "truth": <truth>, "stops"?: [<id>], "lasts"?: <span>, "lapse"?: <lapse>}]}`: every claim ([AKASHA-2](../AKASHA-2/SPEC.md)), or, given an entity, every claim whose `says` or `believes` effect has it as `entity`, of those `select` picks, each with that effect's `entity` and its truth, and, for a `believes` claim, the events whose `believes` effect with `ends` gives it up in some history, and, where its effect holds `lasts`, that span or range of spans, as written, and the effect's lapse for believing the claim |
| `open` | `{"select"?: <select>}` | `{"questions": [<open question>]}`: the open questions `select` picks (below) |
| `fit` | `{"event": <event id>, "point": "start" \| "end", "from"?: <date>, "to"?: <date>}` | `{"stretches": [<stretch>], "undecided": [<stretch>]}`: the stretches of world time where that point can lie with every other record kept and every check met, within `from` and `to`, and those not decided (below) |

### View

Every question is asked of a **view** of the world: the branch it is answered in and the marks added to the histories it reads. The input of every question may hold the view beside the fields its row gives, `branch` in a world with branches alone, elsewhere being a member its form does not give:

```
"branch"?: <branch id>, "marks"?: {<name>: <mark>}
```

The view is read the same way for every question, and a row gives only what its question asks of the world so viewed. Each of its fields is read whole whatever the question, so a question whose answer reads no point of the histories still refuses for marks that leave none (Marks).

#### Branches

In a world with branches ([AKASHA-9](../AKASHA-9/SPEC.md)), the input of every question may hold `"branch": <branch id>`, and the question is then answered in that branch: over the records that hold there and the histories of that branch. A question without it is asked in each branch, and its answer is

```
{"branches": [{"branch": <branch id>, ...}]}
```

each entry holding the fields of the answer in that branch beside `branch`, ordered by `branch`. `record`, `between`, `order` and `fit` read only the records and the one world clock, which every branch shares, and answer once whether `branch` is given or not; `record` gives the record with its `branches`. `find` and `search` answer once, and with `branch` hold only the records that hold in it; with a `select` that holds `place` or `during`, which read the histories of a branch, they are answered as `timeline` is.

In a branch, `timeline`, `changes` and `claims` read the events that hold there. `who` of an event that does not hold in the branch has empty `participants` and `involves`, and its `knowers` are the entities that know it there along predecessors or by a way the records of that branch give ([AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches)). A knower's ways and stops are those that count for its readings in the branch and for their predecessors, and each way also holds `branch`, the branch whose records give it. `stages` lists the stages in the branch, and `stage` in `age` or `where` that names a start whose event does not hold in the branch means no stage there.

#### Marks

A work shows its history from moments that are often no event of the canon: a part of a work set in some winter, a moment three days after a man arrived, the year's festival an entity says is already past. The input of every question may hold **marks**, points of the question's own, each under a name of the id grammar ([AKASHA-1](../AKASHA-1/SPEC.md#records)):

```
mark = {"time": <time>, "occurrence_of"?: <recurrence id>}
```

A mark lies where its time places a point ([AKASHA-8](../AKASHA-8/SPEC.md)), and with `occurrence_of` it is an occurrence of that recurrence as an event with `occurrence_of` is ([AKASHA-5](../AKASHA-5/SPEC.md)). A mark is a point of the one world clock and in no branch, so its recurrence may be one of any branch. Any anchor of the input, the time of a mark's included, may be `{"mark": <name>}` for the mark's point:

| question | where a mark's point may stand |
|---|---|
| `between` | `from`, `to` |
| `age`, `where` | `at`, as an anchor or inside a time |
| `who` | `at`, as an anchor or inside a time, and the anchors of `that` |
| `truth` | the anchors of an item's proposition |
| a list question | the anchors of `select`'s `during` (Selection) |

A field that takes an event id, such as `order`'s `a` and `b`, a `stage` or a `precedes`, takes no mark, as a mark is a point and not an event.

Marks are added to the histories only while the question is answered, and never to the world. A mark is a point of the histories and no record, so no list of the world's entries holds it, and an answer, its grounds included, names a mark only by its name. Where the marks may lie at more than one place, the question is answered over every placement: a truth is `true` only when it holds wherever the marks may be, a range, a length or ages hold every placement, and a pick or a place is `"open"` where it holds at some placements and not at others. A question asked with marks reads the histories with them placed whatever its row, so its answer holds `limits_reached` where placing them stopped at a limit (Answers). `fit` reads the records alone, so marks that some history can place change none of its stretches.

The moment a part of a work takes place, in the seventh month of the people's calendar, and that year's festival, are:

```
{"moment": {"time": {"at": {"calendar": "cal_lunar", "month": 7}}},
 "festival": {"time": {"after": {"mark": "moment"}, "offset": {"calendar": "cal_lunar", "year": 0}}, "occurrence_of": "rec_lantern"}}
```

and "this year's festival is already past" is the `truth` item `{"when": {"point": {"mark": "moment"}, "time": {"after": {"mark": "festival"}}}}`. With the same marks, "how old is she then" is `age` with `"at": {"mark": "moment"}`, and "what happened in the month after" is `timeline` with `"select": {"during": {"after": {"mark": "moment"}, "offset": {"calendar": "cal_lunar", "month": 1}}}`.

Marks that leave no history refuse the question, with one reason at `/marks` whose problem is `"time"`. An anchor `{"mark": <name>}` whose name is not among the marks is not of its form.

A mark is named by the anchor `{"mark": <name>}` and by nothing else. An object of that form where the input holds a value that is not an anchor, such as a relation's or an attribute's value in a fluent pattern or a proposition, is that value as written, with marks or without.

So a moment of a work is named once in each question asked of it, and every question reads the world as of that moment.

### Selection

A question whose answer is a list of the world's entries, `find`, `search`, `timeline`, `changes`, `claims` or `open`, takes `select`, which picks the entries the list holds:

```
select = {"type"?: <kind>, "entity"?: <entity id>, "place"?: <place id>, "during"?: <time>}
```

A `select` holds at least one of its fields, and one that holds none is not of its form. An entry is in the answer where `type`, if held, picks it and the other fields, if any is held, pick it together (below), and without `select` every entry is.

`entity`, `place` and `during` are the fields of an event selector ([AKASHA-5](../AKASHA-5/SPEC.md#effects)), read in the branch the question is answered in. They pick an entry where the event selector they make picks an event the entry rests on, and an entry that rests on no event is not picked by them:

| question | the events an entry rests on |
|---|---|
| `find`, `search` | the record, where it is an event |
| `timeline` | the event |
| `changes` | the event whose effect makes the change |
| `claims` | the event whose `says` or `believes` effect gives the claim to its holder |
| `open` | the events the open question names: a `time` question's `event`; a `source` question's `event`, where it has one, and each of its `by`; each event of the `stays` of a `route` question's `trips`. A `question` or `claim` question names none |

`type` picks by the entry's kind: for `find` and `search` the records of that `type`, and for `open` the open questions of that kind (Open questions). A `type` that is none of them, or any `type` in the `select` of `timeline`, `changes` or `claims`, is not of its form, and refuses with problem `"form"` at `/select/type`.

`place` and `during` pick an event by where it lies, so they may pick an entry in some histories and not in others ([AKASHA-5](../AKASHA-5/SPEC.md#effects)). An entry is in the answer where it is picked in some history. Where `select` holds `place` or `during`, every entry of the list holds `"picked"`: `"true"` where it is picked in every history, and `"open"` where in some and not in others. An entry that is an id, of `find`, is then written `{"id": <id>, "picked": <truth>}`. Without them an entry is picked in every history or in none, and no entry holds `picked`.

So "what happened with her", "what happened at the old house" and "what happened in 1996" are one `timeline` with `entity`, `place` or `during`, "who passed the back corridor that night" is `place` and `during` together, and "what she said that year" is `claims` with the same `select`.

### Page

A question whose answer holds a list of the world's entries takes `page`, which gives part of that list. The input of each question the table names may hold `"page": <page>` beside the fields its row gives:

```
page = {"size": <positive integer>, "skip"?: <non-negative integer>}
```

| question | the list `page` cuts |
|---|---|
| `find` | `ids` |
| `search` | `hits` |
| `timeline` | `events` |
| `stages` | `stages` |
| `who` | `knowers` |
| `where` | `places` |
| `changes` | `changes` |
| `claims` | `claims` |
| `open` | `questions` |
| `fit` | `stretches` |

A `page` holds `size`, may hold `skip`, and holds no other member, and `skip` is 0 where it is not given. With `page`, the list holds the entries that follow the first `skip` of it, in its own order, and of those the first `size`, or every one where fewer follow. The list it cuts holds the entries `select` picks (Selection), so a page is a part of what `select` keeps. Where entries of the list follow the page, the answer holds `"more": <integer>` beside the list, the count of those entries, and where none follows it holds no `more`. A `skip` that leaves no entry gives an empty list. Without `page` the list holds every entry, and the answer holds no `more`. The other lists of an answer, `who`'s `participants` and `involves` and `fit`'s `undecided`, are given whole.

`truth` takes no `page`: its items are the asker's, and its answer holds each of them. A question not in the table takes none either. A `page` in the input of either is a member its row does not give, and refuses with problem `"extra"` at `/page`.

Of five events that `timeline` with `{"select": {"entity": "mara"}}` lists, `"page": {"size": 2}` gives the first two and `"more": 3`, `{"size": 2, "skip": 4}` the fifth alone and no `more`, and `{"size": 2, "skip": 5}` an empty list.

A question answered in each branch (Branches) cuts the list of each branch's entry on its own, and each entry holds its own `more`. Asked in each branch of a world where three of the events hold in `b1` and all five in `b2`, `{"size": 2}` answers

```
{"branches": [{"branch": "b1", "events": [<event>, <event>], "more": 1},
              {"branch": "b2", "events": [<event>, <event>], "more": 3}]}
```

So a list that goes on past its page always says so, and `skip` is how its rest is read.

### Timeline

`timeline` lists the events its `select` picks.

The events are listed in a **topological order** of the order of their starts, over the one world clock: an event comes before another when its start is no later than the other's start in every history and earlier in some, and an event that comes before another is listed before it. Where more than one event may come next, the one with the least id, in ascending code point order, comes first, so the order is the same in every implementation. So an event is listed after an event `order` answers it is `"after"`, unless their two starts are the same in every history, and after the event its `time` names in `{"after": <id>}`, since it starts after that event's end.

### Search

A record's **text**, for `search`, is its id, `name`, aliases, `summary`, `question` and, for a rule, `text`. `search` ranks the records whose text matches the input's text, by full-text relevance such as SQLite's FTS5 gives with BM25, as the implementation chooses, and with no language model. Which records it returns, their order and their scores are not fixed by this spec, and may differ between implementations and between versions of one; a score orders the hits of one answer and means nothing across answers. Hits are ordered by descending score and then by id. The answer holds every record the implementation finds to match, and a `page` gives part of them (Page).

`search` is for finding the records a person may mean by a word. What holds of them is asked of the exact questions, with the ids it finds.

### Knowers at a time

With `at`, `who` asks who knows the event or the proposition there. An entity's knowing is then read as a `knows` without `entity` reads it of each entity ([AKASHA-2](../AKASHA-2/SPEC.md)): in any stage of the entity that holds the instant, so one who has ended knows nothing there, and where `at` is a time, at some instant the time allows. `knowers` holds

- each entity whose knowing there is `"true"`, whether a way or a stop of it is listed or only a statement, or ways that each hold in some histories, make it so, and
- each entity the answer without `at` holds, one with a way or a stop, whose knowing there is `"open"`.

An entity whose knowing stays `"undecided"` is held whether the answer without `at` holds it or not, as a larger limit may find it `"true"` ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)).

Each entry holds that `truth` beside `entity`, and the `ways` and `stops` the answer without `at` gives it, whenever they lie, or none where it gives the entity none. `participants` and `involves` are as without `at`.

An entity whose knowing is `"open"` and that the answer without `at` does not hold is left out: in an open world that is nearly every entity from the start of the event on, as each may have come to know it by no recorded way. One a record gives a way in some histories alone is left out so too. So an entity not in the answer is not said not to know, and neither does an empty list say that no one did: where a statement says only that someone knew, no one entity surely did. Whether anyone knew, or a given entity, is asked with `truth` ([proof/PROOF.md](proof/PROOF.md#6-what-who-at-a-time-says-of-someone-knowing)).

### Changes

A **fluent pattern** is a fluent ([AKASHA-5](../AKASHA-5/SPEC.md)) with any of its fields but `kind` left out. It matches every fluent of its kind that has the values it gives, so `{"kind": "attribute", "entity": "teo"}` matches every attribute of `teo`, and `{"kind": "relation", "a": "teo"}` every relation of which `teo` is `a`, with any value or none. A relation pattern's `value`, as a relation fluent's, is any JSON value but `null`.

`changes` answers an entry for each effect of an event that starts a fluent the pattern matches, and for each `relation` effect with `ends` that stops one, equal entries once (Answers): the event's id, the fluent the effect names, a relation's with its `value` where the effect gives one, `"start"` or `"stop"`, the range of the event's end, where the change takes place, the ages there of the fluent's entity, its `a` for a relation, in the stage the effect's reference means, or `null` where it has none ([AKASHA-8](../AKASHA-8/SPEC.md)), and the time that entity has lived there: its personal time in that stage at the change, written as a length ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)), or `null` where its first stage has no recorded start or the reference means no stage there. An `attribute` effect stops every other value of its key, and a `relation` effect without `ends` every other value of its `a`, `relation` and `b`; those stops are not entries, and a pattern without `value` lists every value its key, or its `a`, `relation` and `b`, is given, in turn. An entity's own `attributes` and `relations` hold before every point and are not changes. An entry of a start whose effect holds `lasts` holds that span or range of spans, as written, and the effect's lapse for the fluent it starts (Answers); a lapse is not an entry of its own. Entries are ordered by event and then by fluent, as JSON text in the compact form of [AKASHA-7](../AKASHA-7/SPEC.md#text-forms).

The answer lays out what the records give, and judges nothing of it: the ages and the time lived at which each recorded general was made one, from which the asker sees whether one was the youngest. Whole years cannot tell 16..17 from 17, and `between` separates them. That is a fact of the records, not of the world, which may hold generals no record names.

### Items

An item of `truth` is answered with its proposition's truth ([AKASHA-2](../AKASHA-2/SPEC.md)). An item whose proposition names an id the world does not hold, one whose record is not of the type or kind its field requires ([AKASHA-5](../AKASHA-5/SPEC.md#fields)), or a `stage` whose event holds no start of the entity it goes with, is answered `"not-in-canon"`, and the question does not refuse for it. An item's `label` is the asker's name for it, returned as given and not looked up.

With `subset`, an array of the ids of a **subset** of the records, which may be empty or name one twice, each item's truth is taken over the time constraints of those records and of the view's marks alone (Marks), the others dropped as a minimal conflicting set drops them ([AKASHA-1](../AKASHA-1/SPEC.md#validation)): `"true"` where they allow no history with the proposition false, `"false"` where they allow none with it true, and `"undecided"` otherwise, as a history a subset allows may not be one the world allows. An item `"undecided"` over the whole world may be decided over a subset, such as the events `timeline` gives for a person, a place or a period, and a truth decided over a subset is the truth over the whole world with the same marks.

### Grounds

With `"grounds": true`, an item whose truth is `"true"`, `"false"` or `"open"` holds `grounds`, what the records decide it by. An item `"undecided"` or `"not-in-canon"` holds none, and without `"grounds": true` none does.

For `"true"` or `"false"`, `{"records": [<id>]}`: a subset over which the item has the same truth, its justification, found by a deletion filter as the time phase's minimal conflicting set is ([AKASHA-1](../AKASHA-1/SPEC.md#validation)): start from every record that adds a time constraint, or from those of `subset` where it is given, take them in ascending code point order of their ids, and drop each one where the remaining set still gives the truth. The ids are in ascending code point order. A subset's truth is the world's (Items), so the time constraints of these records decide the item whatever the others' are, read with every effect the world holds.

For `"open"`, `{"true": [<projection>], "false": [<projection>]}`: what the histories in which the proposition is true hold apart from those in which it is false. A **projection** is `{"of": <thing>, "values": <values>}`, a thing and its values over the histories the records allow in which the proposition is true, under `true`, or false, under `false`. A thing is listed, on both sides, exactly where its values on the two sides differ. The things are each point of the world and of the view's marks, each length between two points of the anchors and events the proposition names, its inner propositions' included, and each thing a history fixes ([AKASHA-2](../AKASHA-2/SPEC.md#truth)) that the records or the proposition read, as the table gives. A thing nothing reads is none of these, as the truth does not turn on it:

| thing | values |
|---|---|
| an anchor, an event's point or a mark's | the point's range ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)) |
| `{"entry": {"event": <id>, "index": <integer>, "point": "from" \| "to"}}`, the point the `from` or the `to` of the event's participant entry at `index`, from 0, places | its range |
| `{"lapse": {"event": <id>, "index": <integer>}}`, the point of the lapse of the event's effect at `index`, from 0 ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)) | its range, over the histories in which it has one, `null` where in none |
| `{"calendar": <id>, "era"?: <name>}`, a calendar's or an era's start ([AKASHA-3](../AKASHA-3/SPEC.md#other-calendars)), and `{"recurrence": <id>}`, a recurrence's first point ([AKASHA-5](../AKASHA-5/SPEC.md#recurrences)), each written as a time refusal's `points` writes the point ([AKASHA-1](../AKASHA-1/SPEC.md#refusals)) | its range |
| `{"length": [<anchor>, <anchor>]}`, the two in ascending order as JSON text in the compact form ([AKASHA-7](../AKASHA-7/SPEC.md#text-forms)) | the length from the first to the second |
| `{"comes": {"entity": <id>, "stage"?: <id> \| null, "knows" \| "believes": <event id or proposition>}}` | `[<boolean>]`: whether the entity came to know or believe it through no recorded way, or, for an entity with two stages neither of which is on the other's line, each stage of it, with `stage` |
| `{"came": {"entity": <id>, "stage"?: <id> \| null, "knows" \| "believes": <event id or proposition>}}`, the same | the range of the instant it came so, over the histories in which it did, `null` where in none |
| `{"position": {"entity": <id>, "stage": <id> \| null, "at": <anchor>}}`, for an anchor a `located` reads | `[<place id> \| null]`: where the stage is at the anchor's point, over the histories in which the stage holds that point and no lasting stay of it does ([AKASHA-11](../AKASHA-11/SPEC.md#whereabouts-in-one-history)), `null` for somewhere no record names; `[]` where there is no such history |
| `{"initial": <fluent without value>}` | `[<JSON value> \| null]`: an attribute's value before its first change, of those the records give it, `null` for none of them, or `[<boolean> \| {"value": <JSON value>}]` for a relation: `{"value": <value>}` where it holds then with a value, of those the records give its `a`, `relation` and `b`, `true` where it holds without a value, and `false` where it holds with none of these. A relation's value is held in an object so that a boolean value is not read as whether it holds, and a world that never writes a relation's `value` answers `true` or `false` alone |
| `{"referent": {"entity": <id>, "at": <anchor>}}`, for a reference without `stage` in the proposition or a statement that more than one stage can mean | `[<id> \| null]`: each stage that holds the anchor's point and the reference means there in some of them, by the event of its start, `null` for a first stage with none recorded; `[]` where none holds it |
| `{"stop": {"entity": <id>, "event": <id>}}`, for a stop without `stage` that more than one stage can hold | `[<id> \| null]`: the stage it belongs to, the same way, of every such stop the event holds |
| `{"personal": {"entity": <id>, "stage": <id> \| null, "at": <anchor>}}`, for an anchor an `age` or `lived` reads | the length of the stage's personal time at the anchor's point ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time)) |
| `{"did": {"entity": <id>, "stage": <id> \| null, "event": <id>, "role"?: <string>}}`, for an event with `others` and an entity none of its entries has | `[<boolean>]`: whether the stage took part, in the role where given |
| `{"present": {"entity": <id>, "stage": <id> \| null, "event": <id>}}`, the same | the range of an instant at which the stage was there, over the histories in which it took part, `null` where in none |
| `{"text": <string>}` | `[<boolean>]`: the value of each `text` proposition with that string and no `truth` |

A `located` in the proposition, or in one a record asserts ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)), reads the position of the place it names as well as that of the entity: a place that lies in the entity does not contain it.

Lists of values are in ascending order as JSON text in the compact form. Projections are ordered by `of` the same way. Where an implementation leaves either side's histories unvisited, as its search is bounded, the item holds no grounds, as an `"undecided"` one does: a side read in part would list a thing as the same on both sides that differs. In a world with branches the item's grounds are read in its branch, for an `in` the one it names ([AKASHA-2](../AKASHA-2/SPEC.md#propositions)). Of what the records read in another branch they list only what bears on that one: whether a stage took part in an event that holds in it, and when it was at the event there, and what an entity whose line there passes through the other came to know or believe in the other.

The proposition may read what a history fixes in another branch too: an `in` inside it reads there, a `did` that reads whether one took part beyond the list of an event with `others` reads whether they were there in each branch the event holds in ([AKASHA-9](../AKASHA-9/SPEC.md#what-holds-in-a-branch)), and `knows` or `believes` of an entity whose line passes through that branch reads what came to be known or believed there, and whether what is known holds there ([AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches)), and a `fluent` of an entity whose line begins there reads its value before the first change ([AKASHA-9](../AKASHA-9/SPEC.md#personal-time-across-branches)). What a history fixes in two branches is two things, so a `comes`, `came`, `position`, `initial`, `present` or `text` it reads in a branch other than the item's is listed with that branch beside it, as in `{"text": <string>, "branch": <id>}`. Whether a stage took part in an event is one thing in every branch, so `did` holds none.

So "Oren knows of the city's fall when the king dies", `open` where no record gives him a way of knowing it, has `{"of": {"comes": {"entity": "oren", "knows": "ev_fall"}}, "values": [true]}` and the range of `came` from the fall's start to before the king's death under `true`, and `[false, true]` and a `came` from the king's death on under `false`: the records hold no way, and he knows it in exactly the histories in which he came to know it through none in that window. What record would make it so, a `learns`, a statement, or none, is the author's.

### Open questions

The open questions are, in this order of kinds and within a kind by its key, compared field by field in ascending code point order (an array element by element):

| kind | entry | key |
|---|---|---|
| `question` | `{"kind": "question", "id": <id>}`: a `question` record ([AKASHA-5](../AKASHA-5/SPEC.md)) | `id` |
| `time` | `{"kind": "time", "event": <id>}`: an event whose start is unbounded on at least one side | `event` |
| `source` | `{"kind": "source", "entity": <id>, "event": <id>, "by": [<id>]}` or `{"kind": "source", "entity": <id>, "that": <proposition>, "by": [<id>]}`: an entity, an event or a proposition, and the events of the tellings and actings that need a source ([AKASHA-4](../AKASHA-4/SPEC.md#open-questions)), in ascending code point order | `entity`, then `event` or `that`, a `that` written in the compact form ([AKASHA-7](../AKASHA-7/SPEC.md#text-forms)) |
| `route` | `{"kind": "route", "entity": <id>, "places": [<id>, <id>], "trips": [{"stays": [<id>, <id>], "gap": <bound>}], "known": <integer>}`: an entity and two places in ascending code point order; for each pair of its stays between them that raises the question, the ids of the records that give the two stays, in ascending code point order: an event, or for a lasting stay a place's `within` gives, the place; and the most time between them, a bound ([AKASHA-8](../AKASHA-8/SPEC.md)); and the shortest recorded route time in granules of the reference calendar's last unit ([AKASHA-11](../AKASHA-11/SPEC.md#routes)). `trips` is ordered by `stays` | `entity`, `places` |
| `claim` | `{"kind": "claim", "claim": <name>}`: a claim whose truth is `"open"` | `claim` |

`open` answers those its `select` picks, in the same order, so a `type` there keeps the open questions of that kind alone (Selection).

### Fit

`fit` removes the constraints the event's own `time`, `duration` and `end` put on the given point, and keeps every other constraint, including those they put on the other point alone. It answers the stretches where the point can lie such that the world with the point there passes the time and checks phases of [AKASHA-1](../AKASHA-1/SPEC.md):

```
stretch = {"from": <end> | null, "to": <end> | null}
end     = {"date": <date>, "strict": <boolean>}
```

An end is the instant at the start of the granule of the reference calendar's last unit that `date` names, written as [AKASHA-8](../AKASHA-8/SPEC.md) writes a range's dates, and `strict` is `true` when the point cannot lie at that instant itself. `null` is an unbounded side. The stretches of the answer are disjoint, those of each list in time order. A stretch of `stretches` holds no instant where the point cannot lie, and no instant where it can lies outside every stretch of `stretches` and `undecided`. `undecided` holds the instants the implementation has not decided; one that decides every instant leaves it empty, and then the answer is exact.

`from` and `to` are dates of the reference calendar without `era`. With `from`, the answer holds only the instants from the start of its granule on, and with `to`, only those before the end of its granule; a stretch `from` cuts starts at the start of its granule, not strict, and one `to` cuts ends at the start of the granule after it, strict. Where the point can lie in a recurrence's window, a partial date's granule ([AKASHA-3](../AKASHA-3/SPEC.md)) or a part form's window ([AKASHA-8](../AKASHA-8/SPEC.md)) and nothing bounds them on a side, the stretches go on without end on that side. A `fit` whose answer would then hold infinitely many stretches refuses, with one reason for each such side not bounded by `from` or `to`: at `/from` for the earlier side and `/to` for the later, with problem `"unbounded"`. An implementation that cannot tell whether a side holds infinitely many stretches holds that side in `undecided` instead.

## Interactions

Ranges, anchors and times are [AKASHA-8](../AKASHA-8/SPEC.md). Truth, claims and statements are [AKASHA-2](../AKASHA-2/SPEC.md). Ways of knowing and stays are [AKASHA-4](../AKASHA-4/SPEC.md) and [AKASHA-11](../AKASHA-11/SPEC.md), and so are the open questions each derives. `question` records and fluents are [AKASHA-5](../AKASHA-5/SPEC.md). The impact report of a change is [AKASHA-1](../AKASHA-1/SPEC.md), not a question here. What holds in a branch is [AKASHA-9](../AKASHA-9/SPEC.md).

## Alternatives considered

**A general query language.** It would let a reader ask anything, and every implementation would need to agree on its whole grammar and evaluation. The questions here are the ones asked again and again; a proposition already covers any yes-or-no question about the history, through `truth`.

**Scene times as events of the canon.** Where propositions anchor only on events, a quest's or an episode's moment has to be put into a copy of the world as an event. A work's moment is not the history's, and an event made for it would sit in the canon for every other work.

**A verdict by the line's voice.** Each item could say how the work presents it, as narration, a thought or speech, and be answered `ok`, `contradicts` or `pov` (a character wrong or lying) from its truth. How a work reads a false line, a narrator's contradiction or a character's lie, is the work's: those voices belong to a narrative medium, and Akasha is not weighted toward any kind of work (A3 of [the criteria](../review/CRITERIA.md)). Such a verdict is a fixed function of the truth and a voice the asker supplies, so the asker derives it from the truth (A1).

**Marks of `truth` alone.** An earlier draft gave marks to `truth` only, as the points its items are read at. A scene's moment is a property of the world read, not of one question: "how old is she in this scene", "where is he then" and "what happened in the month after it" are `age`, `where` and `timeline` at the same moment, and each would have needed marks of its own, or the moment an event of the canon. As part of the view, marks are read once for every question, as `branch` is, and any anchor of an input may name one. They stay points of the histories, so a list of the world's entries never holds one.

**Any object `{"mark": <name>}` as a mark.** The input could be read with every object of that form, wherever it stands, taken for the mark's point. But a relation's or an attribute's value is any JSON value the author chooses, and an author's value of that form would then be read as a point, or refused where it names no mark. A mark is a point, so only a field that takes a point may name one.

**A scene as an event in a batch given with `--with`.** It answers the same items, but the asker must invent an id and a record the canon will never hold for each point, and points placed from one another, such as a scene and that year's festival, become records of a batch that refer to one another by those ids. Marks are named within the one question that holds them and refer to one another there. A mark adds a point to the question and nothing to the world.

**One scene time per question.** An earlier draft gave `truth` one point, the scene. A character in the seventh month says that this year's festival is already past: the line is about a second point, the occurrence of the festival in the scene's year, which no event of the canon records, because occurrences are recorded only when something is said of them. Named marks say both, and a mark that is an occurrence is what a scene time would have needed a form of its own for.

**An anchor for "the occurrence of a recurrence in the granule holding a point".** It names the festival of the scene's year directly, but it is one more anchor form for one case, and a mark with `occurrence_of` and an offset of 0 says the same with the forms there are.

**Refusing a `fit` the implementation cannot decide whole.** It never answers wrongly, but one partial date or recurrence anywhere in the world would leave the author nothing. Holding the undecided instants beside the decided ones keeps every instant that is known, and says where to look.

**An example history as the grounds of `"open"`.** The search that decides `"open"` finds one history with the proposition true and one with it false, and showing what each holds costs nothing more. Which two it finds depends on the order it searches in, so two implementations would ground the same truth differently. The values over all the histories on each side are the same for every implementation.

**Grounds in every answer.** Grounds of `"true"` or `"false"` cost a truth for each record that adds a time constraint, as a refusal's set does, and a scene check asks many items. They are asked for where wanted.

**A question for the condition of truth.** A question could answer, for an `"open"` proposition, exactly which histories have it true, as cases of conditions over what a history fixes. It needs every constraint the reasoner holds named in the records' terms and simplified, and it answers apart from the truth it explains. The grounds stay beside the truth, each projection exact on its own; how two things depend on each other shows only where it is a length between two points the proposition names.

**A subset picked by selectors.** `subset` could pick records as `timeline` picks events, by entity, place and period. A period picks an event by where it may lie, which some histories leave open (Timeline), so the subset would depend on the histories it is asked over. Ids name a subset exactly, and `timeline` gives them.

**A subset for every question.** Over a subset a history is never found, only the absence of one. A truth needs only that; the lists of what is `"open"` and the ranges the other questions answer need histories found, and any of their entries can be asked as a `truth` item.

**`fit` by sampling instants.** Probing a grid and bisecting misses a narrow stretch where an event cannot go. The answer has to be exact, because the author chooses from it.

**A question that answers "the youngest" or "the usual".** Such a question judges a whole class, and the canon is an open world: a record not yet written may hold a younger general. Laid out as `changes` lays it out, the same facts let the asker judge, and say "of the generals recorded".

**A question per selector.** `at` for a place and `during` for a period could each be a question of its own. Each would answer the same list of events in the same shape, and a question that needs a place and a period together would need a third. One selector whose fields each pick events, and which keeps the events they all pick, gives every combination.

**Fields of its own for each list question.** An earlier draft gave `timeline` `entity`, `place` and `during`, `claims` an `entity` and `open` a `kind`, each written for its question's first use, and `find` and `changes` none. A narrowing one list had, another lacked, and `timeline`'s `entity` picked a wider set than the event selector's `involves`. One `select`, read by one rule for every list, gives each list every narrowing, and a field added to it reaches them all. `claims` keeps `entity`, the claim's holder, as what it is asked of: a claim rests on its event, which may also name those it is told to or about.

**The pick's truth under `truth`.** `timeline`'s entries held whether each was picked as `truth` in that draft. A claim's entry holds the claim's own truth under that name, and `find`'s entries are ids, so one name for the pick in every list could not be `truth`. `picked` is that name, and it is written only where a pick can differ between histories, so an answer without `place` and `during` is as it was.

**A cut of its own for `search`.** An earlier draft gave `search` a `limit`, the most hits it returned, and no other list a cut, and `search` without it returned as many hits as the implementation chose. A list cut that way did not say it was cut, nor how to read the rest, and every list long enough to want a cut would have grown its own field. `limit` is also the word for a resource limit ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)), a bound on an implementation's work, not on what an answer holds. One `page`, read the same way for every list, says where it cut by `more`, reaches the rest by `skip`, and leaves `search` without it every hit.

**`find` matching by relevance.** `find` answers exactly, so two implementations agree on it. A ranking cannot be fixed without fixing an index and a scoring method every implementation must reproduce, so it is a question of its own whose answer says it is not exact.

**`who` at a time giving every entity that may know.** Each entity's knowing is `"open"` from the start of an event on where no record speaks of it, places and things included, so the list would be nearly the world's entities and its size would say nothing of the event. `where` leaves out the places an entity may be at with no stay the same way.

**`who` at a time reading an entity as its name does.** A `knows` that names one who has died is read after their end, as an honour given to the dead is, and it stays `true`. A list read so would answer who knew on some day with everyone who ever had, the dead among them, and would differ from what a `knows` without `entity` says of the same instant.

## Notes

**Note.** Full-text search over text without spaces between words, or with words that change their endings, such as Korean or Japanese, needs a tokenizer that does not split at spaces alone; SQLite's FTS5 trigram tokenizer is one. An implementation's index is its own table ([AKASHA-7](../AKASHA-7/SPEC.md)).

**Note.** One way to compute `fit` without sampling: within `from` and `to`, or wherever the answer is finite, the time phase alone leaves the point finitely many intervals, one where every constraint is a difference bound and more where some are disjunctions ([AKASHA-8](../AKASHA-8/SPEC.md)), and the checks split them only at instants derived from the other points' ranges and the travel times between places, finitely many. Testing one instant between each two of them costs one solve each. This is a reading of the checks of [AKASHA-11](../AKASHA-11/SPEC.md), not a measured result.
