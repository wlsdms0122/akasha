# Akasha

Akasha keeps the records of one fictional world, the **canon**, and answers questions about it. This guide is for an author, usually an LLM session, who writes records and asks questions through the `akasha` command line.

## 1. What Akasha is

- One world lives in one bundle, a folder such as `rivers.akasha`. Every work set in the world reads the same bundle.
- The records are the canon. You write facts from the omniscient view. What a character says or believes is recorded as theirs, and Akasha computes its truth against the facts.
- Akasha refuses a change only when it is surely contradictory. What is unknown or undecided is accepted and kept open.
- The records allow one or more histories. A proposition is `"true"` when it holds in every history, `"false"` when it holds in none, and `"open"` otherwise.
- Akasha does the arithmetic: dates, ages, elapsed time, travel, who knows what and when. You state what was said and compute nothing.

The model, its terms and the list of specs are in [spec/README.md](spec/README.md). Each section below links the spec that decides the details.

## 2. Build and run

```
cd package
swift build -c release
```

The binary is `package/.build/release/akasha`. The examples below call it `akasha`.

```
akasha help            # every command, the question names and the exit statuses
akasha help apply      # one command
akasha help ask        # every question with the form of its input
akasha apply --help    # --help after a command is that command's help
```

Every command but `help` writes one JSON value to standard output. The exit status is 0 when it answered or accepted, 1 when it refused (the refusal is on standard output), and 2 when it could not run (standard output is empty and one line on standard error says why: arguments not of a form, a path that exists, a path that is not a folder, or a file that cannot be opened or made). The commands are [AKASHA-10](spec/AKASHA-10/SPEC.md). The bundle, the export and import are [AKASHA-7](spec/AKASHA-7/SPEC.md).

## 3. The working loop

1. Make the world once: `akasha init rivers.akasha` writes `{}`.
2. Write a batch and apply it on standard input: `akasha apply rivers.akasha < batch.json`.
3. Read the output. Exit 0 gives the **impact**: what the batch changed in dates, order, ages, fluents, truths and open questions. Exit 1 gives the **refusal**: the stage that refused and every reason. Fix the batch and apply it again. A refused batch changes nothing.
4. To see what a batch would do without keeping it, add `--dry-run`: `akasha apply rivers.akasha --dry-run < batch.json`.
5. Ask a question with its input on standard input: `echo '{"entity": "bram"}' | akasha ask rivers.akasha timeline`.
6. To ask of the world as a batch would leave it, without applying it: `akasha ask rivers.akasha claims --with try.json < input.json`. A batch that refuses makes the question refuse with the batch's refusal.
7. To read or edit the world as text: `akasha export rivers.akasha rivers-export` writes `akasha.json`, `records/<id>.json` and `log.jsonl`. `akasha import rivers-export rivers2.akasha` makes a new world from such a folder and holds every record to the same stages.

The world keeps every accepted batch with its `rationale` as its revision history. Write the rationale in the author's terms.

## 4. Batches and records

A batch ([AKASHA-1](spec/AKASHA-1/SPEC.md#batches)) is `{"rationale": <string>, "ops": [<op>]}` with at least one op. An op is `{"op": "put", "record": <record>}`, which inserts the record or replaces the record with the same id whole, or `{"op": "delete", "id": <id>}`. A put never merges fields: to change one field, put the whole record again.

Every record has a `type` and an `id`. An id is unique across all types and matches `[a-z][a-z0-9_-]*`, at most 200 characters. A field its type does not give refuses at the shape stage. Leave an optional field out rather than writing `null`: `"name": null` refuses with `form`.

### Calendar ([AKASHA-3](spec/AKASHA-3/SPEC.md))

A world that holds any time, date or span holds exactly one calendar without `base`, the reference calendar. Fields: `units` (biggest first; each `{"name", "per"?, "first"?}`, `per` required on every unit but the first, `first` default 1), and optional `epoch`, `cycles` (`{"name", "unit", "per", "start"}`), `parts` (`{"name", "of", "from", "to"}`), `eras` (`{"name", "start"}`), `age` (`{"unit", "first"?}`). Other calendars add `base` and `start`. Without `age`, an age counts whole granules of the first unit, years here, from the birth instant. With `age`, it counts them from the start of the granule of `unit` that holds the birth to the start of the one that holds the instant, the first granule counting as `first` (default 0): `{"unit": "day"}` makes someone 73 on her birthday even when the hour of her birth is unknown, and `{"unit": "year", "first": 1}` makes a child 1 at birth and one more each new year.

```json
{"type": "calendar", "id": "cal",
 "units": [{"name": "year"}, {"name": "month", "per": 12}, {"name": "day", "per": 30}, {"name": "hour", "per": 24, "first": 0}],
 "cycles": [{"name": "week", "unit": "day", "per": 7, "start": {"year": 1, "month": 1, "day": 1}}],
 "parts": [{"name": "night", "of": "day", "from": 21, "to": 4}, {"name": "summer", "of": "year", "from": 6, "to": 8}]}
```

A **date** names units from the first, without a gap: `{"year": 320, "month": 6, "day": 14}`. A **span** is a length in units: `{"day": 3}`, `{"month": 1, "day": 3}`. Wherever a span goes, a range of spans may go instead, for a length known only within bounds: `{"least": {"year": 10000000}, "most": {"year": 100000000}}` is ten to a hundred million years. `least` may place no farther than `most` from any granule, and nearer from some; ends that place alike from every granule are the span itself and refuse.

### Entity and place ([AKASHA-5](spec/AKASHA-5/SPEC.md#entities))

Fields: `kind` (a string; `"place"` is the one kind Akasha reads), and optional `name`, `aliases`, `within` (places only: the place that holds it), `attributes` (key to any JSON value, before any event changes it), `relations` (`[{"relation", "b", "value"?}]`).

```json
{"type": "entity", "id": "mill", "kind": "place", "name": "the mill", "within": "millford", "attributes": {"state": "working"}}
{"type": "entity", "id": "bram", "kind": "person", "name": "Bram", "aliases": ["the miller"]}
```

### Event ([AKASHA-5](spec/AKASHA-5/SPEC.md#events), [AKASHA-8](spec/AKASHA-8/SPEC.md#events-in-time))

Fields: `summary`, and optional `place`, `participants`, `involves` (`[{"entity", "stage"?}]`, concerned but not present), `time`, `duration` (a span), `end` (a time), `public` (`true`: everyone comes to know it), `others` (`true`: more were present than listed), `uses`, `effects`, `occurrence_of` (a recurrence id), `branches`.

A **participant entry** is `{"entity", "stage"?, "role"?, "place"?, "from"?, "to"?, "lived"?, "knows"?}`. `from` and `to` are anchors or times that bound this entity's presence inside the event; `"knows": false` means taking part is not a way of knowing the event.

An **effect** has a `kind` ([AKASHA-5](spec/AKASHA-5/SPEC.md#effects)):

| kind | fields |
|---|---|
| `exists` | `entity` alone: the start of its first stage, a birth; with `"ends": true` and optional `stage`: a stop, a death; with `"from": <event id or ids>` and optional `lived`: a later stage ([AKASHA-8](spec/AKASHA-8/SPEC.md#stages-and-personal-time)) |
| `attribute` | `entity`, `key`, `value` (`null` for none) |
| `relation` | `a`, `relation`, `b`, optional `value` (any JSON value but `null`), optional `"ends": true` |
| `location` | `entity`, `place`, at most one of `way` and `means` |
| `learns` | `entity`, one of `of` (event id or `{"during": <time>}` or `{"involves": <id>}`) and `that` (a proposition), optional `from` or `"ends": true`, optional `way` without `ends` |
| `says` | `entity`, optional `to` (entity ids), `claim` (a proposition) |
| `believes` | `entity`, `claim` (a proposition), optional `"ends": true` |

```json
{"type": "event", "id": "ev_wedding", "summary": "Ada marries Cole in Saltharbour",
 "time": {"at": {"year": 320, "month": 6, "day": 14}}, "place": "saltharbour",
 "participants": [{"entity": "ada", "role": "bride"}, {"entity": "cole", "role": "groom"}, {"entity": "bram"}],
 "effects": [{"kind": "relation", "a": "ada", "relation": "spouse", "b": "cole"}]}
```

A relation with a `value` keeps one value per `a`, `relation` and `b`, as an attribute keeps one per key: after `{"kind": "relation", "a": "lia", "relation": "calls", "b": "kain", "value": "name"}`, Lia no longer calls Kain `"nunim"`.

Leave out what the author has not decided. An event without `time` lies wherever the other records allow, and Akasha lists it as an open `time` question.

### Route ([AKASHA-11](spec/AKASHA-11/SPEC.md#routes))

Fields: `a`, `b` (place ids), `travel` (a span: the least time between them), and optional `means` (such as `"horse"`; without it the route bounds every trip), `period` (a time when it can be taken), `branches`. A route bounds every trip between the places it serves. Two stays of one entity that no history leaves far enough apart refuse at the checks stage, unless a `location` effect with `way` between them explains the move.

```json
{"type": "route", "id": "rt_coast_road", "a": "millford", "b": "saltharbour", "travel": {"day": 3}}
```

### Statement and claims ([AKASHA-2](spec/AKASHA-2/SPEC.md#statements))

A **statement** is a proposition the canon asserts: `holds`, and optional `branches`. It narrows the histories to those where it is true, so it can refuse a later batch at the time stage.

```json
{"type": "statement", "id": "st_cole_unaware",
 "holds": {"not": {"knows": {"entity": "cole", "event": "ev_fire", "at": "ev_wedding"}}}}
```

The canon is an open world: a record not yet written is not evidence. Before a fluent's first change, each history gives it a value of its own ([AKASHA-5](spec/AKASHA-5/SPEC.md#fluents)), so if Teo takes the shard in `ev_take` and nothing else is written, whether he holds it before `ev_take` is `"open"`, and `truth` with `"grounds": true` names `{"initial": ...}` as what decides it. A writer who knows he did not hold it says so with a statement, and the answer becomes `"false"`:

```json
{"type": "statement", "id": "st_no_shard_before",
 "holds": {"not": {"fluent": {"relation": {"a": "teo", "relation": "holds", "b": "shard"}}, "at": {"before": "ev_take"}}}}
```

A **claim** is not a record. It is the proposition of a `says` effect, or of a `believes` effect without `ends`, named `<event id>/<n>` with *n* the effect's index in `effects`. A claim never refuses a batch; Akasha computes its truth. Reordering an event's effects renames its claims.

### Rule, open question, branch ([AKASHA-5](spec/AKASHA-5/SPEC.md#rules-open-questions-and-branches), [AKASHA-9](spec/AKASHA-9/SPEC.md))

```json
{"type": "rule", "id": "rl_millers", "text": "Only a guild miller may grind grain inside Millford."}
{"type": "open", "id": "op_fire_cause", "question": "Who started the fire?", "about": ["ev_fire"]}
{"type": "branch", "id": "br_leaves", "summary": "Bram goes back to Millford"}
```

Akasha does not read a rule's text. A world with branch records has branches: an event, recurrence, statement or route with `"branches": [<branch id>]` holds only in those branches, and every other record holds in all of them. Questions then answer per branch unless the input names one with `"branch"`.

```json
{"type": "event", "id": "ev_bram_returns", "summary": "Bram rides home to Millford",
 "branches": ["br_leaves"],
 "time": [{"after": "ev_wedding"}, {"after": "ev_wedding", "offset": {"least": {"day": 0}, "most": {"day": 5}}}], "place": "millford",
 "participants": [{"entity": "bram"}], "effects": [{"kind": "location", "entity": "bram", "place": "millford", "means": "horse"}]}
```

### Recurrence ([AKASHA-5](spec/AKASHA-5/SPEC.md#recurrences))

Fields: `summary`, `first` (a time), `every` (a span), and optional `until` (an anchor), `branches`. An occurrence is recorded as an event with `occurrence_of` only when something is said about it.

```json
{"type": "recurrence", "id": "rc_market", "summary": "Market day in Saltharbour",
 "first": {"at": {"year": 320, "month": 1, "day": 1}}, "every": {"day": 7}}
{"type": "event", "id": "ev_market_day", "summary": "Cole sells salt at the market",
 "occurrence_of": "rc_market", "time": {"after": "ev_wedding"}, "place": "saltharbour", "participants": [{"entity": "cole"}]}
```

Every example in this section was put together in one batch and accepted by a dry run on the world of section 8.

## 5. Propositions and time

A **proposition** ([AKASHA-2](spec/AKASHA-2/SPEC.md#propositions)) is one of these objects. Fields with `?` are optional.

| form | holds when |
|---|---|
| `{"did": {"entity"?, "stage"?, "event", "role"?}}` | the entity took part in the event; without `entity`, the event happened |
| `{"says": {"entity", "stage"?, "that", "event"}}` | the event has a `says` effect of the entity with that claim |
| `{"knows": {"entity"?, "stage"?, "event" or "that", "at", "except"?}}` | the entity knows the event or the proposition at `at`; without `entity`, someone does |
| `{"believes": {"entity"?, "stage"?, "that", "at", "except"?}}` | the entity believes `that` at `at` |
| `{"located": {"entity", "stage"?, "place", "at"}}` | the entity is at the place or inside it |
| `{"exists": {"entity", "stage"?, "at"}}` | the entity is in world time there |
| `{"age": {"entity", "stage"?, "value", "at", "calendar"?}}` | its age is `value` |
| `{"lived": {"entity", "stage"?, "from", "to", "value"}}` | it lives the span `value` of its own time between two anchors |
| `{"elapsed": {"from", "to", "value"}}` | anchor `to` lies the span `value` after anchor `from` |
| `{"precedes": {"a", "b"}}` | event `a` ends no later than event `b` starts |
| `{"when": {"point", "time"}}` | the anchor lies where the time places it |
| `{"fluent": <fluent>, "stage"?, "at"}` | the fluent holds; a fluent is `{"attribute": {"entity", "key", "value"}}` or `{"relation": {"a", "relation", "b", "value"?}}` |
| `{"not": <proposition>}` | the inner one does not hold |
| `{"in": <branch id>, "holds": <proposition>}` | the inner one holds in that branch |
| `{"text": <string>, "truth"?: true or false}` | the recorder says so; not evaluated |

An **anchor** ([AKASHA-8](spec/AKASHA-8/SPEC.md#points)) names a point of an event: `{"event": "ev_fire", "point": "start"}` or `"end"` names either point, and `"ev_fire"` alone is its end as the anchor of an `after` form and its start everywhere else. Every `at` is an anchor or a time; at a time, a proposition is true when it holds at some instant the time allows.

A **time** ([AKASHA-8](spec/AKASHA-8/SPEC.md#time-forms)) is one form, or an array of forms that all hold:

| form | the point lies in |
|---|---|
| `{"at": <date>, "part"?: <part>}` | the date's granule, or that part of it |
| `{"after": <anchor>, "offset": <span>, "ordinal"?: true, "part"?: <part>}` | the granule the span places after the anchor's; `before` likewise |
| `{"after": <anchor>}` | after the anchor's point, not at it, without end; `before` likewise |
| `{"part": <part>}` | that part of any granule: at night, in summer |

`{"after": "ev_fire"}` is after the fire was over, wholly outside it, and `{"before": "ev_fire"}` before it began. A `time` places the start, and the end too unless `duration` or `end` is given: ten days that end before the fire are `"duration": {"day": 10}, "end": {"before": "ev_fire"}`, while `"time": {"before": "ev_fire"}` with that `duration` only begins before it. Within five days after it is the array `[{"after": "ev_fire"}, {"after": "ev_fire", "offset": {"least": {"day": 0}, "most": {"day": 5}}}]`. `{"after": {"event": "ev_fire", "point": "start"}, "offset": {"day": 0}, "part": "night"}` is the night of the day the fire began. Offsets count calendar granules, not lengths. Ranges, lengths and ages in answers are written as [AKASHA-8](spec/AKASHA-8/SPEC.md#ranges-lengths-and-ages) gives: a range is `{"earliest": <date or null>, "latest": <date or null>}`, a length is `{"least": <bound or null>, "most": <bound or null>}` with a bound `{"value", "strict"}` in the last unit, and ages are `{"least", "most"}` or `null`.

## 6. Questions

Every question takes a JSON object on standard input and answers a JSON object ([AKASHA-6](spec/AKASHA-6/SPEC.md#questions)). `akasha help ask` lists the same inputs.

| question | input | answer |
|---|---|---|
| `record` | `{"id"}` | `{"record", "start"?, "end"?}`: the record, with an event's ranges |
| `find` | `{"text"}` | `{"ids"}`: records whose id, name, alias, summary or question contains the text |
| `search` | `{"text", "limit"?}` | `{"reference": true, "hits": [{"id", "score"}]}`, best first |
| `timeline` | `{"entity"?, "place"?, "during"?}`, at least one | `{"events": [{"id", "range", "truth"}]}`, in the order of their starts |
| `between` | `{"from": <anchor>, "to": <anchor>}` | a length |
| `order` | `{"a", "b"}` (event ids) | `{"order": "before" or "after" or "open"}` |
| `age` | `{"entity", "stage"?, "at"}` | `{"ages": <ages> or null}` |
| `stages` | `{"entity"}` | `{"stages": [{"start", "from", "stops", "lived"}]}` |
| `who` | `{"event"}` or `{"that": <proposition>}` | `{"participants", "involves", "knowers": [{"entity", "ways", "stops"}]}` |
| `where` | `{"entity", "stage"?, "at"}` | `{"places": [{"place", "truth", "stays"}]}` |
| `truth` | `{"items": [{"label", "proposition"}], "marks"?, "part"?, "grounds"?}` | `{"items": [{"label", "truth", "grounds"?}]}` |
| `changes` | `{"fluent": <fluent pattern>}` | `{"changes": [{"event", "fluent", "change", "range", "ages", "lived"}]}` |
| `claims` | `{"entity"?}` | `{"claims": [{"claim", "entity", "truth", "stops"?}]}` |
| `open` | `{"kind"?}` | `{"questions": [{"kind", ...}]}`, of `kind` alone where given: `open` records, events with no settled time, and the other kinds [AKASHA-6](spec/AKASHA-6/SPEC.md#open-questions) lists |
| `fit` | `{"event", "point": "start" or "end", "from"?, "to"?}` | `{"stretches", "undecided"}`: where that point can lie |

A truth is `"true"`, `"false"`, `"open"` or `"undecided"` (a case the implementation did not decide), and `truth` also answers `"not-in-canon"`. With `"grounds": true`, `truth` says what decides each item ([AKASHA-6](spec/AKASHA-6/SPEC.md#grounds)). An input not of its form refuses with exit 1: `{"refused": {"stage": "question", "reasons": [{"field", "problem"}]}}`, for example `{"field": "/id", "problem": "absent"}` for an id the world does not hold.

## 7. Reading a refusal and an impact

A refusal ([AKASHA-1](spec/AKASHA-1/SPEC.md#refusals)) is `{"refused": {"stage", "reasons"}, "impact"?}`. The stages run in order, and the first that finds anything refuses:

1. `shape`: the batch and the records have their forms. A reason has `op` (index in `ops`), `id`, `file`, `field` (a JSON Pointer into the record) and `problem` (`missing`, `extra`, `form`, `absent`, `count`, `cycle`, `locked` or `version`). A misspelt field is `extra`, and so is `within` on a person:
   `{"refused": {"reasons": [{"field": "/nmae", "file": null, "id": "dara", "op": 0, "problem": "extra"}, {"field": "/within", "file": null, "id": "dara", "op": 0, "problem": "extra"}], "stage": "shape"}}`
2. `reference`: every id a record names exists and has the right type or kind. A reason has `id`, `field`, `target` and `problem` (`absent` or `mismatch`):
   `{"refused": {"reasons": [{"field": "/place", "id": "ev_visit", "problem": "absent", "target": "dockside"}], "stage": "reference"}}`
3. `time`: the records allow at least one history. The reasons are a minimal conflicting set of records, each with `says` (the values of the record that constrain time) and `points` (the range the rest of the set allows each point). Change or drop one of them.
4. `checks`: each check holds in some history. The only check is `travel`: a reason gives `entity`, `stays` (the two events), `gap` (the most time between them), `needed` and `route`. A checks refusal also carries the `impact` the batch would have had.

An accepted batch writes its **impact** ([AKASHA-1](spec/AKASHA-1/SPEC.md#acceptance)), seven arrays: `records` (added, replaced or deleted, with an added event's range and a replaced record's changed fields), `moved` (events whose range changed), `order` (pairs of events whose order changed), `age` (participants' ages at their events), `fluent` (fluents and knowing that changed at an event), `truth` (claims and statements whose truth changed), and `open` (open questions opened or closed). Read it after every batch: a change you did not expect in `moved`, `truth` or `fluent` means the batch says more than you meant.

## 8. A worked example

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

It is refused at the checks stage (exit 1). The road takes three days, and the most time between the end of the fire and the start of the wedding is just under three days (`"strict": true`):

```json
{
  "refused": {
    "reasons": [
      {
        "check": "travel",
        "entity": "bram",
        "gap": {"strict": true, "value": 3},
        "needed": 3,
        "route": "rt_coast_road",
        "stays": ["ev_fire", "ev_wedding"]
      }
    ],
    "stage": "checks"
  }
}
```

The refusal also holds the `impact` the batch would have had, left out here. It opens a `way` question: Bram would need a faster way than any recorded route. The fix is the author's choice: Bram leaves the wedding, a faster route is added, or the wedding moves. Here the wedding moves to the 14th (`02-events-fixed.json`, the same batch with `"day": 14`), and it is accepted. Its impact, trimmed to `records`:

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
        {"kind": "says", "entity": "bram", "to": ["cole"], "claim": {"did": {"entity": "ada", "event": "ev_fire"}}},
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

Accepted. The impact shows the claim `ev_bram_tells/0` is false (Ada took no part in the fire), the statement holds, Cole's knowing at the wedding went from open to false, and the telling has no settled time yet:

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

**Questions.** What Bram was part of (`timeline`, input `{"entity": "bram"}`), in the order of their starts. The telling can start on the 10th, and it has no latest date:

```json
{
  "events": [
    {
      "id": "ev_fire",
      "range": {"earliest": {"day": 10, "month": 6, "year": 320}, "latest": {"day": 10, "month": 6, "year": 320}},
      "truth": "true"
    },
    {
      "id": "ev_bram_tells",
      "range": {"earliest": {"day": 10, "month": 6, "year": 320}, "latest": null},
      "truth": "true"
    },
    {
      "id": "ev_wedding",
      "range": {"earliest": {"day": 14, "month": 6, "year": 320}, "latest": {"day": 14, "month": 6, "year": 320}},
      "truth": "true"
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
   "proposition": {"fluent": {"attribute": {"entity": "mill", "key": "state", "value": "burnt"}}, "at": "ev_wedding"}},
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

`akasha ask rivers.akasha claims --with 04-try-early.json < claims.json` refuses with the batch's refusal, at the time stage, and the world is unchanged. The conflicting set is `ev_bram_tells`, `ev_fire`, `ev_wedding` and `st_cole_unaware`, one reason each. Each reason's `points` gives the range the rest of the set allows a point. The reason for the statement, the other three trimmed:

```json
{
  "id": "st_cole_unaware",
  "points": [
    {
      "allows": {"earliest": {"day": 14, "month": 6, "year": 320}, "latest": {"day": 14, "month": 6, "year": 320}},
      "point": {"event": "ev_wedding", "point": "start"}
    }
  ],
  "says": {"/holds": {"not": {"knows": {"at": "ev_wedding", "entity": "cole", "event": "ev_fire"}}}}
}
```

The reason for `ev_bram_tells` shows the other side: the rest of the set allows its end no earlier than the 14th, while its own `time` puts it on the 11th. To keep the early telling, the author changes or deletes the statement, or Cole stops knowing before the wedding. Akasha names the conflict and leaves the choice to the author.
