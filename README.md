# Akasha

Akasha keeps the records of one fictional world, the **canon**, and answers questions about it. This guide is for an author, usually an LLM session, who writes records and asks questions through the `akasha` command line.

## 1. What Akasha is

- One world lives in one bundle, a folder such as `rivers.akasha`. Every work set in the world reads the same bundle.
- The records are the canon. You write facts from the omniscient view. What an entity says or believes is recorded as its own, and Akasha computes its truth against the facts.
- Akasha refuses a change only when it is surely contradictory. What is unknown or undecided is accepted and kept open.
- The records allow one or more histories, each a model of the records (a solution of their constraints); branching-time logic's "history" is what Akasha calls a branch. A proposition is `"true"` when it holds in every history, `"false"` when it holds in none, and `"open"` otherwise, supervaluation's indeterminate value.
- Akasha does the arithmetic: dates, ages, elapsed time, travel, who knows what and when. You state what was said and compute nothing.

## 2. Install and run

Akasha runs on macOS 15 or later and is built from source with Swift 6 (tested with 6.4).

```
git clone https://github.com/wlsdms0122/akasha.git
cd akasha/package
swift build -c release
```

The binary is `package/.build/release/akasha`, one file that needs nothing beside it. Copy it into a folder on your `PATH`, such as `/usr/local/bin`; the examples below call it `akasha`. The files of the worked example (section 10) are in the repository, in `test/conformance/guide`.

```
akasha --version       # the release, and the version of the specification its worlds are written with
akasha help            # every command, the question names and the exit statuses
akasha help apply      # one command
akasha help ask        # every question with the form of its input
akasha apply --help    # --help after a command is that command's help
```

Every command but `help` writes one JSON value to standard output. The exit status is 0 when it answered or accepted, 1 when it refused (the refusal is on standard output), and 2 when it could not run (standard output is empty and one line on standard error says why: arguments not of a form, a path that exists, a path that is not a folder, or a file that cannot be opened or made).

## 3. The working loop

1. Make the world once: `akasha init rivers.akasha` writes `{}`.
2. Write a batch and apply it on standard input: `akasha apply rivers.akasha < batch.json`.
3. Read the output. Exit 0 gives the **impact**: what the batch changed in dates, order, ages, fluents, truths and open questions. Exit 1 gives the **refusal**: the phase that refused and every reason. Fix the batch and apply it again. A refused batch changes nothing.
4. To see what a batch would do without keeping it, add `--dry-run`: `akasha apply rivers.akasha --dry-run < batch.json`.
5. Ask a question with its input on standard input: `echo '{"select": {"entity": "bram"}}' | akasha ask rivers.akasha timeline`.
6. To ask of the world as a batch would leave it, without applying it: `akasha ask rivers.akasha claims --with try.json < input.json`. A batch that refuses makes the question refuse with the batch's refusal.
7. To read or edit the world as text: `akasha export rivers.akasha rivers-export` writes `akasha.json`, `records/<id>.json` and `log.jsonl`. `akasha import rivers-export rivers2.akasha` makes a new world from such a folder and holds every record to the same phases.

The world keeps every accepted batch with its `rationale` as its revision history. Write the rationale in the author's terms.

## 4. Using a world

Writing records is half the work. The other half is asking. Each use below says what you want to know, which question answers it, and how to read the answer. The examples ask the world of section 10 after its batch 3, where Bram tells Cole of the fire, and each is a step of that section's conformance case. A question reads its input on standard input: `echo '{"id": "ev_bram_tells"}' | akasha ask rivers.akasha record`.

### When it happened, and how far apart

- `record`, `{"id": "ev_bram_tells"}`: the record and the range of each of its points. The telling's `start` runs from the 10th of month 6 of year 320 with no latest date (`"latest": null`), and its `end` from the 14th: the statement that Cole knew nothing at the wedding leaves only histories in which the telling ends after the wedding begins.
- `between`, `{"from": "ev_fire", "to": "ev_wedding"}`: `{"least": {"strict": true, "value": 3}, "most": {"strict": true, "value": 5}}`, more than three and less than five days from the start of the fire to the start of the wedding. A length counts the calendar's last unit, and an event id alone is the event's start here (section 7).
- `order`, `{"a": "ev_bram_tells", "b": "ev_wedding"}`: `"before"`, `"after"`, or `"open"` as here.
- `fit`, `{"event": "ev_bram_tells", "point": "start"}`: where you could move the point, all else staying as it is. It sets aside what the event's own `time`, `duration` and `end` say of that point and keeps everything else the records say, travel included. Where the point lies now, its own `time` counted, is the range `record` gives. The telling could start on the 13th at the earliest: Bram was at the fire in Millford on the 10th, and the road to Saltharbour, where he tells Cole, takes three days.

### How old someone was

`age`, `{"entity": "ada", "at": "ev_wedding"}`: `{"ages": {"least": 20, "most": 20}}`. Someone with no recorded birth is at least 0 with no upper bound. `changes` gives the ages at each change as well.

### What happened to someone, or at a place

`timeline`, with a `select` of `entity`, `place` or `during` (a time), or several of them: the events in the order of their starts, each with its range. With `place` or `during`, each also holds `picked`, whether it is one of them. With `{"select": {"entity": "bram", "during": {"at": {"year": 320, "month": 6}}}}`, the fire and the wedding are `"true"` and the telling `"open"`: it may begin after month 6.

Every question that answers a list takes the same `select`: `find`, `search`, `changes`, `claims` and `open` as well. Its `entity`, `place` and `during` keep the entries that rest on an event they pick, such as a change's event or a claim's, and `type` keeps a record type for `find` and `search` or an open question's kind for `open`. So the claims Bram made in month 6 are `claims` with `{"select": {"entity": "bram", "during": {"at": {"year": 320, "month": 6}}}}`.

A long list can be read a part at a time. `"page": {"size": 20}` gives its first twenty entries and, where more follow, `"more"`, how many; `{"size": 20, "skip": 20}` gives the next twenty.

### Where someone was

`where`, `{"entity": "bram", "at": "ev_wedding"}`: `{"places": [{"place": "saltharbour", "stays": ["ev_bram_tells", "ev_wedding"], "truth": "true"}]}`. `stays` are the events that put him there.

### What was true at a moment

`truth` takes a list of items, each a label and a proposition (section 7), so one call can check everything a part of a work takes for granted.

- The mill is `"burnt"` at `{"event": "ev_fire", "point": "end"}`: `"true"`.
- The mill is `"working"` at `{"event": "ev_fire", "point": "start"}`: `"open"`. An effect takes hold at the end of its event, and the fire has no length, so in some histories it begins and ends at the same instant. With a `duration` the answer is `"true"`.
- At a time rather than an anchor, a proposition is true when it holds at some instant the time allows. The mill is `"working"` at `{"before": "ev_wedding"}`: `"true"`, as it worked until the fire. `{"before": ...}` is some time before, not just before.

No question lists every value at a moment. Ask for the fluents you need, or use `changes` for all of an entity's.

### How something changed

`changes`, `{"fluent": {"kind": "attribute", "entity": "mill"}}`: one entry, the fire starting `"state": "burnt"`, with the range of the fire's end, where the change takes place. An entry is an effect that starts a fluent the pattern matches, or a `relation` effect with `ends` that stops one. The value a change replaces has no entry of its own (`"working"` stops at the fire too), and neither does a value the entity record gives before any event. Leave a field out of the pattern to match every value of it: `{"kind": "relation", "a": "ada"}` matches every relation of Ada's.

### Who knows what, and since when

`who`, `{"event": "ev_fire"}`: who took part, who is involved, and who knows it, each knower with the `ways` they came to know and the `stops` where they stopped knowing (the answer is in section 10). With `at`, an anchor or a time, `knowers` holds those who know it then, each with a `truth`: `"true"`, or `"open"` for one the answer without `at` holds, where the records do not settle that moment. One who is gone by then is left out, and so is anyone else whose knowing is `"open"`: one the records say nothing of, or give a way in some histories alone, may still know. For one entity at a moment ask `truth` with `knows`: Cole knows of the fire at no time before the wedding, `{"before": "ev_wedding"}` is `"false"`. `believes` asks the same of what someone holds true.

### Whether what someone said is true

`claims`, `{}` or `{"entity": "bram"}`: each `says` and `believes` claim with its truth against the canon. Bram's claim `ev_bram_tells/0`, that Ada started the fire, is `"false"`. Whether a false claim is a lie or a mistake is the author's to say.

### What is still undecided

`open`, `{}` or `{"select": {"type": "time"}}`: the questions the records leave open, the `question` records the author wrote, events whose start has no earliest or no latest date, knowledge that needs a source, trips that need a route, and claims whose truth is `"open"`. An event known to lie within a month is not listed, though its day is not decided; `record` gives its range. Here the telling has no latest date: `{"questions": [{"event": "ev_bram_tells", "kind": "time"}]}`.

### Why an answer is what it is

`truth` with `"grounds": true` says what decides each item. For a `"true"` or `"false"` item it lists `records`, a set of records whose times alone decide it. They are read with every effect of the world, so the event whose effect made it so may not be among them: what someone believes after a council may rest on the date of a later event alone, the one at which they stop believing it.

For an `"open"` item it lists what the histories in which it is true hold apart from those in which it is false, under `true` and `false`. Two common cases:

- A value before its first change. "Ada and Cole are married in year 319" is open, with `{"of": {"initial": {"kind": "relation", "a": "ada", "b": "cole", "relation": "spouse"}}, "values": [true]}` under `true` and `[false]` under `false`: nothing says whether they were married before the wedding. A statement or Ada's `relations` decides it (section 6).
- An event with no end. "Cole knows of the fire on the 20th" is open: under `true` the telling's end is from the 14th, under `false` from the 21st. The telling's end is unbounded, and so is what it changes. A bound on its end decides it.

### When an answer is undecided or reaches a limit

`"undecided"` means Akasha did not decide a truth, a solver's `unknown`: the records may make it true or false, and Akasha stopped before it found out. Akasha bounds its work by resource limits, each a count of one kind of work, such as `visits`, the branches one search for a history visits; `akasha help` lists them with their defaults. Where some work stopped at a limit, the output names the limits that stopped it in `limits_reached`: `"limits_reached": ["visits"]`. An output that reached a limit is exact in what it decides, but an `"undecided"` in it may be decided under larger limits, and its ranges may be wider than the exact ones. An `"undecided"` in an output that reached no limit stays undecided under any limits. To go further:

- Raise the limits `limits_reached` names, for one command with `--limit`, or for every command in `~/.config/akasha/config.toml`:

  ```
  echo '{}' | akasha ask rivers.akasha claims --limit visits=2000000
  ```

  ```toml
  [limits]
  visits = 2_000_000
  ```

  `--limit` is over the config file, and the config file over the defaults. Raising one limit can make Akasha read more exactly, which may then stop at another limit; `limits_reached` names it, and you raise that one too.
- Narrow with `truth`'s `subset`, naming the records that bear on the item, such as the events `timeline` gives for a person or a period. Akasha then reads the item over those records alone, a smaller search, and a `"true"` or `"false"` it finds there holds in the world.
- Ask a narrower question: a `truth` of one item rather than `claims` of the whole world.

### Trying a change

`apply --dry-run` gives the impact of a batch without keeping it, and `ask --with <batch>` asks of the world as the batch would leave it. Read `moved`, `order`, `fluent` and `truth` in the impact: they show what the change reaches beyond the records it touches. A refusal names the records the change contradicts. Section 10 ends with such a try.

### Finding a record

`find`, `{"text": "miller"}`: `{"ids": ["bram"]}`, the records whose id, name, alias, summary or question contains the text. `search` ranks records by how well they match words.

## 5. Writing so that the answers come out

Akasha answers from what is written and nothing more. These rules explain most surprises.

- **An effect takes hold at the end of its event.** An event whose end is unbounded leaves its effects unplaced, and what they change is `"open"` after it. Bound the end: a `time` placed before something, a `duration` from a placed start, an `end`, or a statement.
- **An event may take no time.** Without `duration`, its start and end may be one instant, so its effects may already hold at its start. Give it a `duration` when the state at its start matters.
- **A form places one point.** An event's `time` places its start, and its end too only when it has neither `duration` nor `end`. Ten days that end before the war are `"duration": {"day": 10}, "end": {"before": "ev_war"}`. With the same form as `time`, they would only begin before it. "Through the 12th" is `"end": {"at": <the 12th>}`.
- **Spans count calendar units.** `{"day": 3}` lasts at least three days and less than four. An offset counts granules: `{"after": "ev_fire", "offset": {"day": 1}}` is any time on the day after the one the fire ended in. With `"ordinal": true` the granule of the anchor counts as the first, so "the fifth day of the funeral" is `{"after": {"event": "ev_funeral", "point": "start"}, "offset": {"day": 5}, "ordinal": true}`. A length known only within bounds is a range of spans (section 6).
- **What is not written is open.** A value before its first change is open unless the entity's `attributes` or `relations` give it, or a statement does. An event with `"others": true` leaves who else was there open, so a `did` of someone not listed in it, or of another stage of someone who is, is `"open"`, not `"false"`.
- **Knowing that someone did it is less than knowing the event.** Whoever knows an event knows who took part in it. Whoever learned only `"that": {"did": {"entity": "bram", "event": "ev_fire"}}` knows that much and not the event, so `who` with `"event"` leaves them out and `who` with that `"that"` lists both. To say nobody knew who did it, deny the `that` form: it rules out knowing the event as well, and denying the event alone leaves the `that` form open.
- **A state can have a length.** `lasts` on an effect says how long what it starts holds when nothing else changes it: `{"kind": "attribute", "entity": "ada", "key": "mood", "value": "angry", "lasts": {"day": 7}}`. A later change ends it sooner, and the answers name the lapse.
- **One record gives a key one value at one point.** Two values of one key in one event, or a start and an `ends` of the same fluent there, refuse.
- **Statements are the canon's, claims are someone's.** A statement narrows the histories and can refuse a later batch. A `says` or `believes` claim never refuses anything, and Akasha computes its truth.

## 6. Batches and records

A batch is `{"rationale": <string>, "ops": [<op>]}` with at least one op. An op is `{"op": "put", "record": <record>}`, which inserts the record or replaces the record with the same id whole, or `{"op": "delete", "id": <id>}`. A put never merges fields: to change one field, put the whole record again.

Every record has a `type` and an `id`. An id is unique across all types and matches `[a-z][a-z0-9_-]*`, at most 200 characters. A field its type does not give refuses at the shape phase. Leave an optional field out rather than writing `null`: `"name": null` refuses with `form`. `akasha help apply` lists the same records and forms, with example batches.

### Calendar

A world that holds any time, date or span holds exactly one calendar without `base`, the reference calendar. Fields: `units` (biggest first; each `{"name", "per"?, "first"?}`, `per` required on every unit but the first, `first` default 1; `per` may be an array with one count for each granule of the unit before it, such as the days of each month, where that unit has an integer `per`), and optional `epoch`, `cycles` (`{"name", "unit", "per", "start"}`), `parts` (`{"name", "of", "from", "to"}`), `eras` (`{"name", "start"}`), `age` (`{"unit", "first"?}`). Other calendars add `base` and `start`. Without `age`, an age counts whole granules of the first unit, years here, from the birth instant. With `age`, it counts them from the start of the granule of `unit` that holds the birth to the start of the one that holds the instant, the first granule counting as `first` (default 0): `{"unit": "day"}` makes someone 73 on her birthday even when the hour of her birth is unknown, and `{"unit": "year", "first": 1}` makes a child 1 at birth and one more each new year.

```json
{"type": "calendar", "id": "cal",
 "units": [{"name": "year"}, {"name": "month", "per": 12}, {"name": "day", "per": 30}, {"name": "hour", "per": 24, "first": 0}],
 "cycles": [{"name": "week", "unit": "day", "per": 7, "start": {"year": 1, "month": 1, "day": 1}}],
 "parts": [{"name": "night", "of": "day", "from": 21, "to": 4}, {"name": "summer", "of": "year", "from": 6, "to": 8}]}
```

A **date** names units from the first, without a gap: `{"year": 320, "month": 6, "day": 14}`. A **span** is a length in units: `{"day": 3}`, `{"month": 1, "day": 3}`. Wherever a span goes, a range of spans may go instead, for a length known only within bounds: `{"least": {"year": 10000000}, "most": {"year": 100000000}}` is ten to a hundred million years. `least` may place no farther than `most` from any granule, and nearer from some; ends that place alike from every granule are the span itself and refuse.

### Entity and place

Fields: `kind` (a string; `"place"` is the one kind Akasha reads), and optional `name`, `aliases`, `within` (places only: the place that holds it), `attributes` (key to any JSON value, before any event changes it), `relations` (`[{"relation", "b", "value"?}]`).

```json
{"type": "entity", "id": "mill", "kind": "place", "name": "the mill", "within": "millford", "attributes": {"state": "working"}}
{"type": "entity", "id": "bram", "kind": "person", "name": "Bram", "aliases": ["the miller"]}
```

### Event

Fields: `summary`, and optional `place`, `participants`, `involves` (`[{"entity", "stage"?}]`, concerned but not present), `time`, `duration` (a span), `end` (a time), `public` (`true`: everyone comes to know it), `others` (`true`: more were present than listed), `uses`, `effects`, `occurrence_of` (a recurrence id), `branches`.

A **participant entry** is `{"entity", "stage"?, "role"?, "place"?, "from"?, "to"?, "lived"?, "knows"?}`. `from` and `to` are anchors or times that bound this entity's presence inside the event; `"knows": false` means taking part is not a way of knowing the event.

An **effect** has a `kind`:

| kind | fields |
|---|---|
| `exists` | `entity` alone: the start of its first stage, a birth; with `"ends": true` and optional `stage`: a stop, a death; with `"from": <event id or ids>` and optional `lived`: a later stage |
| `attribute` | `entity`, `key`, `value` (`null` for none) |
| `relation` | `a`, `relation`, `b`, optional `value` (any JSON value but `null`), optional `"ends": true` |
| `location` | `entity`, `place`, at most one of `way` and `means` |
| `learns` | `entity`, one of `of` (event id or an event selector, `{"entity"?, "place"?, "during"?}` with at least one, the events every field picks: those that name the entity, those at a place within the place, those whose start the time allows) and `that` (a proposition), optional `from` (an entity id, or `{"entity", "stage"}`) or `"ends": true`, optional `way` without `ends` |
| `says` | `entity`, optional `to` (entity ids, each alone or as `{"entity", "stage"}`), `that` (a proposition) |
| `believes` | `entity`, `that` (a proposition), optional `"ends": true` |

An `attribute` effect, and a `relation`, `learns` or `believes` effect without `ends`, may hold `lasts`, a span: how long what it starts holds when no other change stops it.

```json
{"type": "event", "id": "ev_wedding", "summary": "Ada marries Cole in Saltharbour",
 "time": {"at": {"year": 320, "month": 6, "day": 14}}, "place": "saltharbour",
 "participants": [{"entity": "ada", "role": "bride"}, {"entity": "cole", "role": "groom"}, {"entity": "bram"}],
 "effects": [{"kind": "relation", "a": "ada", "relation": "spouse", "b": "cole"}]}
```

A relation with a `value` keeps one value per `a`, `relation` and `b`, as an attribute keeps one per key: after `{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "name"}`, Lia no longer calls Kain `"nunim"`.

Leave out what the author has not decided. An event without `time` lies wherever the other records allow, and Akasha lists it as an open `time` question.

### Route

Fields: `a`, `b` (place ids), `travel` (a span: the least time between them), and optional `means` (the means of travel it is for, such as `"horse"`), `period` (a time when it can be taken), `branches`. A route into a place inside another, as to a hall in a town, is a way into the outer one too. A route without `means` bounds every trip between the places it serves. A route with `means` bounds only the trips that name it. Routes joined one after another bound no trip: one quicker than they take together opens a `route` question and is not refused for it, so to hold a trip to a time, record a route between its two places. Two stays of one entity that no history leaves far enough apart refuse at the checks phase, unless a `location` effect with `way` between them explains the move.

```json
{"type": "route", "id": "rt_coast_road", "a": "millford", "b": "saltharbour", "travel": {"day": 3}}
```

Where the time depends on how one travels, record a route for each means, and one without `means` for the fastest of them. Without that last one, nothing bounds a trip that names no means: a traveller could cross in a day a pass that takes a rider two.

```json
{"type": "entity", "id": "highkeep", "kind": "place", "name": "Highkeep"}
{"type": "route", "id": "rt_pass", "a": "saltharbour", "b": "highkeep", "travel": {"day": 2}}
{"type": "route", "id": "rt_pass_horse", "a": "saltharbour", "b": "highkeep", "travel": {"day": 2}, "means": "horse"}
{"type": "route", "id": "rt_pass_foot", "a": "saltharbour", "b": "highkeep", "travel": {"day": 4}, "means": "foot"}
```

A trip names its means in the `location` effect at its end, `"means": "foot"`. Give it on an event for the journey, one with no `place`, before the first event the entity takes part in there. On an event that happens at that place it holds the trip to nothing: taking part has put the entity there already, when the trip was over. The means holds the trip from the last event before it, so where an event with an open date may fall in between, the trip is not surely too short and is not refused: date the events around a journey that has to be held.

```json
{"type": "event", "id": "ev_bram_walks", "summary": "Bram walks from the wedding over the pass to Highkeep",
 "time": {"after": "ev_wedding"},
 "participants": [{"entity": "bram"}], "effects": [{"kind": "location", "entity": "bram", "place": "highkeep", "means": "foot"}]}
```

### Statement and claims

A **statement** is a proposition the canon asserts: `holds`, and optional `branches`. It narrows the histories to those where it is true, so it can refuse a later batch at the time phase.

```json
{"type": "statement", "id": "st_cole_unaware",
 "holds": {"not": {"knows": {"entity": "cole", "event": "ev_fire", "at": "ev_wedding"}}}}
```

The canon is an open world: a record not yet written is not evidence. Before a fluent's first change, each history gives it a value of its own, so if Teo takes the shard in `ev_take` and nothing else is written, whether he holds it before `ev_take` is `"open"`, and `truth` with `"grounds": true` names `{"initial": ...}` as what decides it. A writer who knows he did not hold it says so with a statement, and the answer becomes `"false"`:

```json
{"type": "statement", "id": "st_no_shard_before",
 "holds": {"not": {"fluent": {"kind": "relation", "a": "teo", "relation": "holds", "b": "shard"}, "at": {"before": "ev_take"}}}}
```

A **claim** is not a record. It is the proposition of a `says` effect, or of a `believes` effect without `ends`, named `<event id>/<n>` with *n* the effect's index in `effects`. A claim never refuses a batch; Akasha computes its truth. Reordering an event's effects renames its claims.

### Rule, question, branch

```json
{"type": "rule", "id": "rl_millers", "text": "Only a guild miller may grind grain inside Millford."}
{"type": "question", "id": "op_fire_cause", "question": "Who started the fire?", "about": ["ev_fire"]}
{"type": "branch", "id": "br_leaves", "summary": "Bram goes back to Millford"}
```

Akasha does not read a rule's text. A world with branch records has branches: an event, recurrence, statement or route with `"branches": [<branch id>]` holds only in those branches, and every other record holds in all of them. Questions then answer per branch unless the input names one with `"branch"`.

```json
{"type": "event", "id": "ev_bram_returns", "summary": "Bram rides home to Millford",
 "branches": ["br_leaves"],
 "time": [{"after": "ev_wedding"}, {"after": "ev_wedding", "offset": {"least": {"day": 0}, "most": {"day": 5}}}],
 "participants": [{"entity": "bram"}], "effects": [{"kind": "location", "entity": "bram", "place": "millford", "means": "horse"}]}
```

### Recurrence

Fields: `summary`, `first` (a time), `every` (a span), and optional `until` (an anchor), `branches`. An occurrence is recorded as an event with `occurrence_of` only when something is said about it.

```json
{"type": "recurrence", "id": "rc_market", "summary": "Market day in Saltharbour",
 "first": {"at": {"year": 320, "month": 1, "day": 1}}, "every": {"day": 7}}
{"type": "event", "id": "ev_market_day", "summary": "Cole sells salt at the market",
 "occurrence_of": "rc_market", "time": {"after": "ev_wedding"}, "place": "saltharbour", "participants": [{"entity": "cole"}]}
```

Every example in this section was put together in one batch and accepted by a dry run on the world of section 10.

## 7. Propositions and time

A **proposition** is one of these objects. Fields with `?` are optional.

| form | holds when |
|---|---|
| `{"did": {"entity"?, "stage"?, "event", "role"?}}` | the entity took part in the event; without `entity`, the event happened |
| `{"says": {"entity", "stage"?, "that", "event"}}` | the event has a `says` effect of the entity with that claim |
| `{"knows": {"entity"?, "stage"?, "event" or "that", "at", "except"?}}` | the entity knows the event or the proposition at `at`, after its end too where no `stage` is named; without `entity`, someone who exists then does, those in `except` left out |
| `{"believes": {"entity"?, "stage"?, "that", "at", "except"?}}` | the entity believes `that` at `at`; the rest as for `knows` |
| `{"located": {"entity", "stage"?, "place", "at"}}` | the entity is at the place or inside it |
| `{"exists": {"entity", "stage"?, "at"}}` | the entity is in world time there |
| `{"age": {"entity", "stage"?, "value", "at", "calendar"?}}` | its age is `value` |
| `{"lived": {"entity", "stage"?, "from", "to", "value"}}` | it lives the span `value` of its own time between two anchors |
| `{"elapsed": {"from", "to", "value"}}` | anchor `to` lies the span `value` after anchor `from` |
| `{"precedes": {"a", "b"}}` | event `a` ends no later than event `b` starts |
| `{"when": {"point", "time"}}` | the anchor lies where the time places it |
| `{"fluent": <fluent>, "stage"?, "at"}` | the fluent holds; a fluent is `{"kind": "attribute", "entity", "key", "value"}` or `{"kind": "relation", "a", "relation", "b", "value"?}` |
| `{"not": <proposition>}` | the inner one does not hold |
| `{"in": <branch id>, "holds": <proposition>}` | the inner one holds in that branch |
| `{"text": <string>, "truth"?: true or false}` | the recorder says so; not evaluated |

An **anchor** names a point of an event: `{"event": "ev_fire", "point": "start"}` or `"end"` names either point, and `"ev_fire"` alone is its end as the anchor of an `after` form and its start everywhere else. Every `at` is an anchor or a time; at a time, a proposition is true when it holds at some instant the time allows.

A **time** is one form, or an array of forms that all hold:

| form | the point lies in |
|---|---|
| `{"at": <date>, "part"?: <part>}` | the date's granule, or that part of it |
| `{"after": <anchor>, "offset": <span>, "ordinal"?: true, "part"?: <part>}` | the granule the span places after the anchor's; `before` likewise |
| `{"after": <anchor>}` | after the anchor's point, not at it, without end; `before` likewise |
| `{"part": <part>}` | that part of any granule: at night, in summer |

`{"after": "ev_fire"}` is after the fire was over, wholly outside it, and `{"before": "ev_fire"}` before it began. A `time` places the start, and the end too unless `duration` or `end` is given: ten days that end before the fire are `"duration": {"day": 10}, "end": {"before": "ev_fire"}`, while `"time": {"before": "ev_fire"}` with that `duration` only begins before it. Within five days after it is the array `[{"after": "ev_fire"}, {"after": "ev_fire", "offset": {"least": {"day": 0}, "most": {"day": 5}}}]`. `{"after": {"event": "ev_fire", "point": "start"}, "offset": {"day": 0}, "part": "night"}` is the night of the day the fire began. Offsets count calendar granules, not lengths. Ranges, lengths and ages in answers are written this way: a range is `{"earliest": <date or null>, "latest": <date or null>}`, a length is `{"least": <bound or null>, "most": <bound or null>}` with a bound `{"value", "strict"}` in the last unit, and ages are `{"least", "most"}` or `null`.

## 8. Questions

Every question takes a JSON object on standard input and answers a JSON object. `akasha help ask` lists the same inputs.

| question | input | answer |
|---|---|---|
| `record` | `{"id"}` | `{"record", "start"?, "end"?}`: the record, with an event's ranges |
| `find` | `{"text", "select"?}` | `{"ids"}`: records whose id, name, alias, summary or question contains the text |
| `search` | `{"text", "select"?}` | `{"exact": false, "hits": [{"id", "score"}]}`, best first |
| `timeline` | `{"select"}` | `{"events": [{"id", "range"}]}`, in the order of their starts |
| `between` | `{"from": <anchor>, "to": <anchor>}` | a length |
| `order` | `{"a", "b"}` (event ids) | `{"order": "before" or "after" or "open"}` |
| `age` | `{"entity", "stage"?, "at"}` | `{"ages": <ages> or null}` |
| `stages` | `{"entity"}` | `{"stages": [{"start", "from", "stops", "lived"}]}` |
| `who` | `{"event", "at"?}` or `{"that": <proposition>, "at"?}` | `{"participants", "involves", "knowers": [{"entity", "truth"?, "ways", "stops"}]}`, `truth` where `at` is given |
| `where` | `{"entity", "stage"?, "at"}` | `{"places": [{"place", "truth", "stays"}]}` |
| `truth` | `{"items": [{"label", "proposition"}], "subset"?, "grounds"?}` | `{"items": [{"label", "truth", "grounds"?}]}` |
| `changes` | `{"fluent": <fluent pattern>, "select"?}` | `{"changes": [{"event", "fluent", "change", "range", "ages", "lived"}]}` |
| `claims` | `{"entity"?, "select"?}` | `{"claims": [{"claim", "entity", "truth", "stops"?}]}` |
| `open` | `{"select"?}` | `{"questions": [{"kind", ...}]}`, of `select`'s `type` alone where given: `question` records, events whose start is unbounded on a side, knowledge that needs a source, trips that need a route, and claims whose truth is `"open"` |
| `fit` | `{"event", "point": "start" or "end", "from"?, "to"?}` | `{"stretches", "undecided"}`: where that point can lie |

`select` is `{"type"?, "entity"?, "place"?, "during"?}` with at least one: the entries every field picks, `type` by a record's type for `find` and `search` or an open question's kind for `open`, and the others by the events an entry rests on, as a `learns` effect's event selector picks events. With `place` or `during`, each entry holds `"picked": "true"` or `"open"`, and an id of `find` becomes `{"id", "picked"}`.

`page` is `{"size", "skip"?}`, taken by every question that answers a list of the world's entries: the `ids` of `find`, the `hits` of `search`, the `events` of `timeline`, the `stages` of `stages`, the `knowers` of `who`, the `places` of `where`, the `changes` of `changes`, the `claims` of `claims`, the `questions` of `open` and the `stretches` of `fit`. The list then holds its entries after the first `skip`, 0 where not given, and of those the first `size`, after `select`; where entries follow them, the answer holds `"more"`, how many, beside the list. Without `page` the whole list is given. In a world with branches each branch's list is cut on its own. `truth` takes no `page`.

Every input may also hold a view beside its own fields: `branch`, in a world with branches, and `marks`, `{<name>: {"time", "occurrence_of"?}}`, points of the question's own added to the histories while it is answered, such as the moment a part of a work takes place. Any anchor in the input may then be `{"mark": <name>}`: `age` or `where` `at` the moment, `between` it and an event, a `select` whose `during` is after it, or a `truth` item read at it. A mark is no record, so no list holds one, and marks that leave no history refuse with `{"field": "/marks", "problem": "time"}`.

A truth is `"true"`, `"false"`, `"open"` or `"undecided"` (a case Akasha did not decide, a solver's `unknown`), and `truth` also answers `"not-in-canon"`. With `"grounds": true`, `truth` says what decides each item. An input not of its form refuses with exit 1: `{"refused": {"phase": "question", "reasons": [{"field", "problem"}]}}`, for example `{"field": "/id", "problem": "absent"}` for an id the world does not hold.

## 9. Reading a refusal and an impact

A refusal is `{"refused": {"phase", "reasons"}, "impact"?}`. The phases run in order, and the first that finds anything refuses:

1. `shape`: the batch and the records have their forms. A reason has `op` (index in `ops`), `id`, `file`, `field` (a JSON Pointer into the record) and `problem` (`missing`, `extra`, `form`, `absent`, `count`, `cycle`, `locked` or `version`). A misspelt field is `extra`, and so is `within` on a person:
   `{"refused": {"phase": "shape", "reasons": [{"field": "/nmae", "file": null, "id": "dara", "op": 0, "problem": "extra"}, {"field": "/within", "file": null, "id": "dara", "op": 0, "problem": "extra"}]}}`
2. `reference`: every id a record names exists and has the right type or kind. A reason has `id`, `field`, `target` and `problem` (`absent` or `mismatch`):
   `{"refused": {"phase": "reference", "reasons": [{"field": "/place", "id": "ev_visit", "problem": "absent", "target": "dockside"}]}}`
3. `time`: the records allow at least one history. The reasons are a minimal conflicting set of records, each with `constraints` (the values of the record that constrain time) and `points` (the range the rest of the set allows each point, `null` on a side it does not bound). Change or drop one of them.
4. `checks`: each check holds in some history. The only check is `travel`: a reason gives `entity`, `stays` (the two events), `gap` (the most time between them), `needed` and `route`. A checks refusal also carries the `impact` the batch would have had.

An accepted batch writes its **impact**, seven arrays: `records` (added, replaced or deleted, with an added event's range and a replaced record's items that differ, each a JSON Pointer such as `/effects/0` or `/attributes/mood`), `moved` (events whose range changed), `order` (pairs of events whose order changed), `age` (participants' ages at their events), `fluent` (fluents and knowing that changed at an event), `truth` (claims and statements whose truth changed), and `open` (open questions opened or closed). Read it after every batch: a change you did not expect in `moved`, `truth` or `fluent` means the batch says more than you meant.

## 10. A worked example

Two towns three days apart by road, a mill fire, a wedding and a lie. The files are in [test/conformance/guide](test/conformance/guide), and the conformance runner checks every step below against the binary. Outputs are shown compact; the binary writes them indented.

```
$ akasha init rivers.akasha
{}
```

**Batch 1**, the calendar, the places, the road and the people (`01-world.json`):

```json
{
  "rationale": "The calendar, two towns joined by a road, and three people",
  "ops": [
    {"op": "put", "record": {
      "type": "calendar", "id": "cal",
      "units": [{"name": "year"}, {"name": "month", "per": 12}, {"name": "day", "per": 30}]
    }},
    {"op": "put", "record": {"type": "entity", "id": "millford", "kind": "place", "name": "Millford"}},
    {"op": "put", "record": {"type": "entity", "id": "saltharbour", "kind": "place", "name": "Saltharbour"}},
    {"op": "put", "record": {
      "type": "entity", "id": "mill", "kind": "place", "name": "the mill", "within": "millford",
      "attributes": {"state": "working"}
    }},
    {"op": "put", "record": {
      "type": "route", "id": "rt_coast_road", "a": "millford", "b": "saltharbour", "travel": {"day": 3}
    }},
    {"op": "put", "record": {"type": "entity", "id": "ada", "kind": "person", "name": "Ada"}},
    {"op": "put", "record": {"type": "entity", "id": "bram", "kind": "person", "name": "Bram", "aliases": ["the miller"]}},
    {"op": "put", "record": {"type": "entity", "id": "cole", "kind": "person", "name": "Cole"}}
  ]
}
```

It is accepted (exit 0). In the impact, `records` lists the eight ids, each as `{"change": "added", "id": "ada"}`, and the six other arrays are empty: no event exists yet, so nothing has a date, an order or a truth.

**Batch 2**, three events, with Bram at the fire in Millford on the 10th and at the wedding in Saltharbour on the 12th (`02-events.json`):

```json
{
  "rationale": "Ada's birth, the mill fire and the wedding, with Bram at both",
  "ops": [
    {"op": "put", "record": {
      "type": "event", "id": "ev_ada_born", "summary": "Ada is born in Millford",
      "time": {"at": {"year": 300, "month": 4, "day": 2}}, "place": "millford",
      "effects": [{"kind": "exists", "entity": "ada"}]
    }},
    {"op": "put", "record": {
      "type": "event", "id": "ev_fire", "summary": "The mill burns down; Bram fights the fire",
      "time": {"at": {"year": 320, "month": 6, "day": 10}}, "place": "mill",
      "participants": [{"entity": "bram"}],
      "effects": [{"kind": "attribute", "entity": "mill", "key": "state", "value": "burnt"}]
    }},
    {"op": "put", "record": {
      "type": "event", "id": "ev_wedding", "summary": "Ada marries Cole in Saltharbour",
      "time": {"at": {"year": 320, "month": 6, "day": 12}}, "place": "saltharbour",
      "participants": [{"entity": "ada", "role": "bride"}, {"entity": "cole", "role": "groom"}, {"entity": "bram"}],
      "effects": [{"kind": "relation", "a": "ada", "relation": "spouse", "b": "cole"}]
    }}
  ]
}
```

It is refused at the checks phase (exit 1). The road takes three days, and the most time between the end of the fire and the start of the wedding is just under three days (`"strict": true`):

```json
{
  "refused": {
    "phase": "checks",
    "reasons": [
      {
        "check": "travel",
        "entity": "bram",
        "gap": {"strict": true, "value": 3},
        "needed": 3,
        "route": "rt_coast_road",
        "stays": ["ev_fire", "ev_wedding"]
      }
    ]
  }
}
```

The refusal also holds the `impact` the batch would have had, left out here. It opens a `route` question: Bram would need a faster route than any recorded one. The fix is the author's choice: Bram leaves the wedding, a faster route is added, or the wedding moves. Here the wedding moves to the 14th (`02-events-fixed.json`, the same batch with `"day": 14`), and it is accepted. Its impact, trimmed to `records`:

```
"records": [
  {
    "change": "added",
    "id": "ev_ada_born",
    "range": {"earliest": {"day": 2, "month": 4, "year": 300}, "latest": {"day": 2, "month": 4, "year": 300}}
  },
  {
    "change": "added",
    "id": "ev_fire",
    "range": {"earliest": {"day": 10, "month": 6, "year": 320}, "latest": {"day": 10, "month": 6, "year": 320}}
  },
  {
    "change": "added",
    "id": "ev_wedding",
    "range": {"earliest": {"day": 14, "month": 6, "year": 320}, "latest": {"day": 14, "month": 6, "year": 320}}
  }
]
```

The rest of it gives `order` `"before"` for each pair of the three events, and in `age` Ada is `{"least": 20, "most": 20}` at the wedding. Bram and Cole have no recorded birth, so their ages are `{"least": 0, "most": null}`.

**Batch 3**, Bram tells Cole that Ada started the fire, and the canon says Cole knew nothing of the fire at the wedding (`03-telling.json`):

```json
{
  "rationale": "Bram tells Cole about the fire, and blames Ada; Cole hears nothing of it before the wedding",
  "ops": [
    {"op": "put", "record": {
      "type": "event", "id": "ev_bram_tells", "summary": "Bram tells Cole that Ada started the fire",
      "time": {"after": "ev_fire"}, "place": "saltharbour",
      "participants": [{"entity": "bram"}, {"entity": "cole"}],
      "effects": [
        {"kind": "says", "entity": "bram", "to": ["cole"], "that": {"did": {"entity": "ada", "event": "ev_fire"}}},
        {"kind": "learns", "entity": "cole", "of": "ev_fire", "from": "bram"}
      ]
    }},
    {"op": "put", "record": {
      "type": "statement", "id": "st_cole_unaware",
      "holds": {"not": {"knows": {"entity": "cole", "event": "ev_fire", "at": "ev_wedding"}}}
    }}
  ]
}
```

Accepted. The impact shows the claim `ev_bram_tells/0` is false (Ada took no part in the fire), the statement holds, Cole's knowing at the wedding went from open to false, and the telling has no latest date yet:

```json
{
  "age": [
    {"entity": "bram", "event": "ev_bram_tells", "new": {"least": 0, "most": null}, "old": null, "stage": null},
    {"entity": "cole", "event": "ev_bram_tells", "new": {"least": 0, "most": null}, "old": null, "stage": null}
  ],
  "fluent": [
    {
      "event": "ev_wedding",
      "holds": {"knows": {"at": "ev_wedding", "entity": "cole", "event": "ev_fire"}},
      "new": "false",
      "old": "open"
    }
  ],
  "moved": [],
  "open": [{"change": "opened", "question": {"event": "ev_bram_tells", "kind": "time"}}],
  "order": [{"a": "ev_ada_born", "b": "ev_bram_tells", "new": "before", "old": null}],
  "records": [
    {
      "change": "added",
      "id": "ev_bram_tells",
      "range": {"earliest": {"day": 10, "month": 6, "year": 320}, "latest": null}
    },
    {"change": "added", "id": "st_cole_unaware"}
  ],
  "truth": [
    {"claim": "ev_bram_tells/0", "new": "false", "old": null},
    {"new": "true", "old": null, "statement": "st_cole_unaware"}
  ]
}
```

**Questions.** What Bram was part of (`timeline`, input `{"select": {"entity": "bram"}}`), in the order of their starts. The telling can start on the 10th, and it has no latest date:

```json
{
  "events": [
    {
      "id": "ev_fire",
      "range": {"earliest": {"day": 10, "month": 6, "year": 320}, "latest": {"day": 10, "month": 6, "year": 320}}
    },
    {
      "id": "ev_bram_tells",
      "range": {"earliest": {"day": 10, "month": 6, "year": 320}, "latest": null}
    },
    {
      "id": "ev_wedding",
      "range": {"earliest": {"day": 14, "month": 6, "year": 320}, "latest": {"day": 14, "month": 6, "year": 320}}
    }
  ]
}
```

Who knows of the fire (`who`, input `{"event": "ev_fire"}`). Bram knows by taking part, and Cole by being told:

```json
{
  "involves": [],
  "knowers": [
    {
      "entity": "bram",
      "stops": [],
      "ways": [{"event": "ev_fire", "way": "participant"}, {"event": "ev_bram_tells", "way": "tells"}]
    },
    {"entity": "cole", "stops": [], "ways": [{"event": "ev_bram_tells", "way": "learns"}]}
  ],
  "participants": [{"entity": "bram"}]
}
```

Four propositions at once (`truth`):

```json
{"items": [
  {"label": "Cole knows of the fire at the wedding",
   "proposition": {"knows": {"entity": "cole", "event": "ev_fire", "at": "ev_wedding"}}},
  {"label": "Cole knows of it once Bram has told him",
   "proposition": {"knows": {"entity": "cole", "event": "ev_fire", "at": {"event": "ev_bram_tells", "point": "end"}}}},
  {"label": "the mill is burnt at the wedding",
   "proposition": {"fluent": {"kind": "attribute", "entity": "mill", "key": "state", "value": "burnt"}, "at": "ev_wedding"}},
  {"label": "Bram tells Cole before the wedding",
   "proposition": {"precedes": {"a": "ev_bram_tells", "b": "ev_wedding"}}}
]}
```

```json
{
  "items": [
    {"label": "Cole knows of the fire at the wedding", "truth": "false"},
    {"label": "Cole knows of it once Bram has told him", "truth": "true"},
    {"label": "the mill is burnt at the wedding", "truth": "true"},
    {"label": "Bram tells Cole before the wedding", "truth": "false"}
  ]
}
```

The telling has no date, but the statement leaves only histories where it ends after the wedding begins, so "Bram tells Cole before the wedding" is false, not open. Ada's age at the wedding (`age`, input `{"entity": "ada", "at": "ev_wedding"}`):

```json
{"ages": {"least": 20, "most": 20}}
```

**Trying a change.** What if Bram told Cole the day after the fire? `04-try-early.json` puts `ev_bram_tells` again, as in batch 3 but with `"time": {"after": "ev_fire", "offset": {"day": 1}}`.

`akasha ask rivers.akasha claims --with 04-try-early.json < claims.json` refuses with the batch's refusal, at the time phase, and the world is unchanged. The conflicting set is `ev_bram_tells`, `ev_fire`, `ev_wedding` and `st_cole_unaware`, one reason each. Each reason's `points` gives the range the rest of the set allows a point. The reason for the statement, the other three trimmed:

```json
{
  "constraints": {"/holds": {"not": {"knows": {"at": "ev_wedding", "entity": "cole", "event": "ev_fire"}}}},
  "id": "st_cole_unaware",
  "points": [
    {
      "allows": {"earliest": {"day": 14, "month": 6, "year": 320}, "latest": {"day": 14, "month": 6, "year": 320}},
      "point": {"event": "ev_wedding", "point": "start"}
    }
  ]
}
```

The reason for `ev_bram_tells` shows the other side: the rest of the set allows its end no earlier than the 14th, while its own `time` puts it on the 11th. To keep the early telling, the author changes or deletes the statement, or Cole stops knowing before the wedding. Akasha names the conflict and leaves the choice to the author.
