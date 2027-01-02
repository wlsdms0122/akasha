# AKASHA-1: Changes are atomic batches

Status: draft

## Summary

A world is changed only by a batch: an ordered list of operations that put or delete whole records. Akasha applies the batch to a copy of the world, validates the result, and either keeps all of it or refuses all of it. A refusal names what conflicts in terms the author can act on. An accepted batch, or one tried as a dry run, reports what it moves: the records it changed, and every date, order, age, state, truth and open question that differs for it. The accepted batches, in order, are the world's revision history, which has nothing to do with world time or with the order of any work.

## Motivation

An author changes their mind while the world is being built: the twin did it, the funeral moves, someone is a year younger. One such decision touches several records at once, and every intermediate state may be contradictory. If records were changed one at a time, Akasha would either refuse a step the author means to fix two steps later, or accept a world that is wrong until the last step lands. A batch is the unit the author thinks in, so it is the unit Akasha validates.

Say a twist makes one man's twin the poisoner: one batch changes who did it, moves where the man was and touches four claims. Refused whole, it comes back with the five records that cannot hold together, which is exactly what the author has to decide.

A batch that is accepted may still do more than the author meant: one funeral moved by two weeks carries every event placed after it, and may turn an alibi from true to open, with nothing contradictory to refuse. Only what holds every record can say how far a change reaches, so the batch reports it, and a dry run reports it before anything is kept. And the order in which a world's decisions were made is in no record, so the accepted batches are kept.

## Rules

### Records

A world is a set of records. Every record has a `type` and an `id`. An id is unique in the world across all types, and it is how every other record refers to it. What each type holds is decided by the spec that introduces the type.

An id is a string of this grammar:

```
id = [a-z] [a-z0-9_-]*
```

that is, ASCII lower-case letters, digits, `_` and `-`, starting with a letter, at most 200 characters long, and none of `con`, `prn`, `aux`, `nul`, `com1` to `com9` and `lpt1` to `lpt9`. A record whose id is not of this form refuses at the shape phase.

**Note.** An id is typed in batches and questions, and in an export ([AKASHA-7](../AKASHA-7/SPEC.md#export-and-import)) it names its record's file, `<id>.json`, and an export is meant to be written on any system. Lower-case ASCII keeps two ids from naming one file on a file system that folds case or normalizes Unicode, such as the default ones of macOS and Windows. The excluded names are device names that Windows does not allow as a file name, with or without an extension, so without them an export of a world holding `con` could not be written there. APFS, ext4 and NTFS each take a file name of at most 255 bytes or UTF-16 units, as their documentation gives, and 200 leaves room for `.json`. A system that limits a whole path, as Windows does unless long paths are enabled, may still fail on a deep folder, which no bound on an id prevents.

### JSON values

Every JSON text Akasha reads, a batch, a question's input, a value stored in a world or a file of an export, is UTF-8 JSON ([RFC 8259](https://www.rfc-editor.org/rfc/rfc8259)) that holds to these, so that every implementation reads the same texts:

- no object holds one name twice, and no string holds a lone surrogate (such as `"\ud800"`);
- it does not begin with a byte order mark (U+FEFF);
- its arrays and objects nest at most 128 deep, one that lies in no other counted as 1;
- each number, written as an integer without a trailing zero times a power of ten, has at most 10^9 digits in the integer and the magnitude of the exponent together, so that its decimal form ([AKASHA-7](../AKASHA-7/SPEC.md#text-forms)) can be written.

A text that is not is not JSON to Akasha, and is refused where text that does not parse is ([AKASHA-7](../AKASHA-7/SPEC.md)).

An **integer** is a JSON number written without a fraction or an exponent, from -(2^53 - 1) to 2^53 - 1. Any other number where a form requires an integer is not of that form, and refuses at the shape phase.

That range bounds the integers Akasha reads. An integer Akasha writes, in an answer or an impact, is the exact value, which may lie outside it: one computed from integers read, such as a length counted in hours between events in years near 2^53 - 1, can lie far past it. It is written in decimal ([AKASHA-7](../AKASHA-7/SPEC.md#text-forms)).

Two JSON values are **equal** when they are equal after parsing: numbers by value, strings by their code points, arrays by their elements in order, and objects when they hold the same names with equal values. Values of two JSON types are not equal. Wherever the specification compares values, records or fields, this is the comparison.

### Batches

A batch is a JSON object:

| field | value |
|---|---|
| `rationale` | a string: why the change is made, in the author's terms |
| `ops` | a non-empty array of operations, applied in order |

An operation is one of:

| op | form | effect |
|---|---|---|
| put | `{"op": "put", "record": <record>}` | inserts the record, or replaces the record with the same id whole |
| delete | `{"op": "delete", "id": <id>}` | removes the record with that id |

Operations are applied in order to a copy of the world. A later `put` of the same id replaces an earlier one in the same batch. A batch or an operation not of these forms, and a `delete` of an id that is not in the copy at that point, refuse at the shape phase. An operation that is not of its form is applied all the same where it can be, so that a fault is not reported again by the operations after it: a `put` whose `record` is an object with a string `id`, and a `delete` whose `id` is a string.

### Validation

The copy is then validated in four phases, in this order. The first phase that finds anything refuses the batch, and later phases are not run.

1. **shape**: the batch and its operations have the forms above, and every record has the fields its type requires, each holding a value of the form its type gives, and no field its type does not give (below).
2. **reference**: every id a record refers to names a record in the copy, of the type or kind its field requires.
3. **time**: the records allow at least one history ([AKASHA-8](../AKASHA-8/SPEC.md)) in which every statement is true ([AKASHA-2](../AKASHA-2/SPEC.md)). A refusal names a minimal conflicting set of records (below).
4. **checks**: every check the live set defines holds. The batch has passed the time phase, so the refusal also reports the impact the batch would have had (below), for the author to weigh the change against what fails.

In a world with branches ([AKASHA-9](../AKASHA-9/SPEC.md)), a count the live set gives per entity is counted in each branch at the shape phase, the time phase finds one placement of the points for every branch at once, and each check runs in each branch, as [AKASHA-9](../AKASHA-9/SPEC.md#checking) gives.

A value that may take one of several forms is held to the one its **discriminator** names:

| value | its form is named by |
|---|---|
| an operation | `op` |
| a record | `type` |
| an effect ([AKASHA-5](../AKASHA-5/SPEC.md)) | `kind` |
| a fluent ([AKASHA-5](../AKASHA-5/SPEC.md)) | `kind` |
| a proposition ([AKASHA-2](../AKASHA-2/SPEC.md)) | which one of `did`, `knows`, `believes`, `says`, `exists`, `located`, `age`, `lived`, `elapsed`, `precedes`, `when`, `fluent`, `not`, `in`, `text` it holds |
| a time ([AKASHA-8](../AKASHA-8/SPEC.md)) | an array: an array of time forms; an object: one time form |
| a time form ([AKASHA-8](../AKASHA-8/SPEC.md)) | the first of `at`, `after`, `before` it holds; with `after` or `before`, an offset form when it holds `offset` and `{"after": <anchor>}` or `{"before": <anchor>}` when it does not; holding none of them, a part form when it holds `part` |
| an anchor ([AKASHA-8](../AKASHA-8/SPEC.md)) | a string: an event id; an object: `event`, or, in a question's input only, `mark` ([AKASHA-6](../AKASHA-6/SPEC.md#marks)) |
| a value that is an anchor or a time, such as a proposition's `at` and a participant entry's `from` | a string: an anchor; an array: a time; an object: an anchor when it holds `event` or `mark`, else a time |
| a `learns` effect's `of` ([AKASHA-5](../AKASHA-5/SPEC.md)) | a string: an event id; an object: an event selector |
| a `learns` effect's `from`, an entry of a `says` effect's `to` ([AKASHA-5](../AKASHA-5/SPEC.md)) | a string: an entity id; an object: `{"entity", "stage"}` |
| a calendar's `start` ([AKASHA-3](../AKASHA-3/SPEC.md)) | a string: an anchor; an array: a time; an object: an anchor when it holds `event`, else a time when it holds `at`, `after` or `before`, else a date |
| a part list ([AKASHA-3](../AKASHA-3/SPEC.md)) | a string: a part's name; an array: an array of them; or `{"calendar": <id>, "part": <string or array of strings>}` |

A value whose discriminator is missing, names no form, or, for a proposition or an anchor object, is more than one of the keys its row names, has one reason, `"form"`, at the value. Otherwise its fields are held to the form named, as a record's are to its type. A form that allows a field only with another, or not with it, refuses a value that breaks this with one reason, `"form"`, at the value.

A date, a span, a range of spans or a part list is held to its calendar's units, cycles, parts and eras ([AKASHA-3](../AKASHA-3/SPEC.md)) only where that calendar is in the copy and passes the shape phase itself. Otherwise only its JSON form is checked at this phase: for a date or a span an object whose values are integers, but for an id under `calendar` and, in a date, a string under `era`; for a range of spans an object of `least` and `most`, each a span; for a part list a string, an array of strings, or an object of `calendar`, an id, and `part`, one of those. A calendar that is absent refuses at the reference phase.

The records that add a time constraint are the events, calendars, recurrences and statements. A minimal conflicting set, a minimal unsatisfiable subset (MUS) taken by record, is found by a deletion filter: start from every record that adds a time constraint, take them in ascending code point order of their ids, and drop each one whose removal is found to leave the remaining set still without a history. Where a search stops at a resource limit ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)) before it finds that, the record is kept, so the set always allows no history, and where no search stopped it is minimal. Dropping a record removes every time constraint it makes, alone or with another record, and nothing else: its points stay, unconstrained by it, and so does what it gives that is not a time constraint, such as a calendar's units. Nor does it remove what every history holds whatever the records say of its points: that an entity's position at one of them is a place that exists then ([AKASHA-11](../AKASHA-11/SPEC.md#whereabouts-in-one-history)). What is left is the set reported.

A refused batch changes nothing.

### Refusals

A refusal is a JSON object:

```
{"refused": {"phase": <phase>, "reasons": [<reason>, ...]}, "impact"?: <impact>, "limits_reached"?: [<name>, ...]}
```

`phase` is `"shape"`, `"reference"`, `"time"` or `"checks"`, and `impact` is written at the checks phase only. `limits_reached` is written where the refusal reached a limit: some of the work that made it stopped at a resource limit, and `limits_reached` names the limits that stopped it ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)); the minimal conflicting set may then hold more records than a minimal one, or be another set than larger limits find, a reason's `allows` is an outer bound, and its `by` may list more changes than the exact one. A refusal lists every reason its phase finds, and a reason is an object whose fields depend on the phase:

| phase | field | value |
|---|---|---|
| shape | `op` | the index in `ops`, from 0, of the operation the reason is about, or, for a record the batch put, of its last `put`; otherwise `null` |
| | `id` | the record's `id` where the reason is about a record whose `id` is a string; for `"absent"`, the `delete`'s `id`; otherwise `null` |
| | `file` | where the reason is about a world's database, an export's file, or a record read from either, whatever the command: where in the world or the export it is, as [AKASHA-7](../AKASHA-7/SPEC.md) gives; otherwise `null` |
| | `field` | a JSON Pointer ([RFC 6901](https://www.rfc-editor.org/rfc/rfc6901)) to the value that is wrong: within the record when the value is in a record and `id` is not `null`, else within the operation when `op` is not `null`, else within what `file` names, as [AKASHA-7](../AKASHA-7/SPEC.md) gives, when `file` is not `null`, else within the batch. For `"count"`, the value counted (an `exists` effect at `/effects/<n>`, a calendar at `""`, the value that needs a reference calendar the world does not hold ([AKASHA-3](../AKASHA-3/SPEC.md#the-calendar-record))), and for `"cycle"` the field that forms it. `""` for a batch that is not JSON or not an object. `null` as [AKASHA-7](../AKASHA-7/SPEC.md) gives for `"locked"` |
| | `problem` | `"missing"`: a required field, or a table, column or file a world or an export must hold, is absent; `"extra"`: a field, or a column of a world, its form does not give; `"form"`: a value not of its field's form; `"absent"`: a `delete` of an id not in the copy; `"count"`: the world holds more or fewer of something than a rule allows, one reason per record that takes part; `"cycle"`: a field forms a cycle between records, one reason per record in it; `"locked"`: another command holds the world's write lock; `"version"`: the version of a world or an export is later than the implementation's (both [AKASHA-7](../AKASHA-7/SPEC.md)) |
| | `branch` | written only in a world with branches: for a `"count"` of what is counted in each branch ([AKASHA-9](../AKASHA-9/SPEC.md#checking)), the branch it fails in; otherwise `null` |
| reference | `id` | the referring record |
| | `field` | a JSON Pointer to the reference within it |
| | `target` | the id referred to |
| | `problem` | `"absent"`: no record has the id; `"mismatch"`: the record is not of the type or kind the field requires, or, for a `stage` or a `from` of an `exists` effect, is an event without the start or the stop of the entity that [AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time) requires; for a `from`, also a stop whose event holds in more than one branch and not in a branch the start's event holds in, and for an `occurrence_of`, a recurrence that does not hold in a branch the event holds in ([AKASHA-9](../AKASHA-9/SPEC.md)) |
| time | `id` | a record of the minimal conflicting set |
| | `branches` | written only in a world with branches: the ids of the branches the record holds in ([AKASHA-9](../AKASHA-9/SPEC.md)), in ascending code point order |
| | `constraints` | an object from a JSON Pointer within the record to the value there, as the record writes it, for each value of the record that makes a time constraint: of an event `/time`, `/duration`, `/end`, `/occurrence_of`, `/place`, `/participants/<n>` for each entry of `participants`, `/uses/<n>` for each entry of `uses`, and `/effects/<n>` for each `exists`, `location` and `learns` effect and each effect with `lasts`, and `/involves/<n>` and `/effects/<n>` for each other entry that refers to an entity whose stages the event's branches do not share ([AKASHA-9](../AKASHA-9/SPEC.md#what-holds-in-a-branch)); of a calendar `/start` and `/eras/<n>/start`; of a recurrence `/first`, `/every` and `/until`; of a statement `/holds`. A pointer is written only where the record holds the value |
| | `points` | an array of `{"point": <point>, "allows": <range>}`, one for each point of the record (below): the range ([AKASHA-8](../AKASHA-8/SPEC.md)) the rest of the set allows it |
| | `fluents` | written only for a statement whose proposition reads a fluent ([AKASHA-5](../AKASHA-5/SPEC.md#fluents)), or an entity's knowing ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)) or believing ([AKASHA-2](../AKASHA-2/SPEC.md#claims)), itself or inside `not` and `in`, and inside what a `knows` knows: an array of `{"fluent": <fluent without value>, "stage"?: <event id>, "at": <anchor or time>, "branch"?: <id>, "by": [<change>], "initial": <boolean>}`, with `"entity": <id>` and `"knows"` or `"believes": <event id or proposition>` in place of `fluent` for knowing or believing, one for each such fluent: what the records but the statement give the fluent where the proposition reads it (below) |
| checks | `check` | the name of the failing check, and beside it the fields the spec that defines the check gives |
| | `branch` | written only in a world with branches: the branch the check fails in ([AKASHA-9](../AKASHA-9/SPEC.md#checking)) |

At the time phase a `point` is an anchor written `{"event": <id>, "point": "start" \| "end"}`, for the point a participant entry's `from` or `to` places ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)) `{"event": <id>, "entry": <n>, "point": "start" \| "end"}`, *n* the entry's index in `participants` from 0 and `"start"` for `from`, for the point of the lapse of an effect with `lasts` ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)) `{"event": <id>, "effect": <n>}`, *n* the effect's index in `effects` from 0, for a calendar's or an era's start `{"calendar": <id>, "era"?: <name>}`, and for a recurrence's first point ([AKASHA-5](../AKASHA-5/SPEC.md)) `{"recurrence": <id>}`.

The points of a record are:

| record | points |
|---|---|
| an event | its start and its end, the point of each `from` and `to` of its `participants`, and the point of the lapse of each effect with `lasts` |
| a calendar | its start, where it has `base` and `start`, and the start of each of its eras |
| a recurrence | its first point |
| a statement | those its proposition is read at: for `when` its `point`; for `elapsed` and `lived` its `from` and its `to`; for `precedes` the end of `a` and the start of `b`; for `exists`, `located`, `age`, `fluent`, `knows` and `believes` its `at`, where that is an anchor; for `not` and `in` those of the proposition it holds; for any other none |

A `fluents` entry writes the fluent of the proposition without its `value`, as [AKASHA-6](../AKASHA-6/SPEC.md#grounds) writes `initial`, and its `stage`, where it holds one, and `at` as the statement writes them; `branch`, written only in a world with branches, is the branch it is read in: each branch the statement holds in, or the one an `in` around it names. Over the histories the records but the statement allow, `by` lists each change of the fluent ([AKASHA-5](../AKASHA-5/SPEC.md#fluents)) that in some of them is its **last change** at the instant the proposition reads it at, or, for a time, at some instant the time allows: a change at or before that instant that no other change of the fluent follows at or before it, a start whose lapse has happened by then not among them. `initial` is `true` where in some of them the fluent has no change at or before that instant, so its value before its first change ([AKASHA-2](../AKASHA-2/SPEC.md#truth)) holds there. A **change** is `{"id", "field", "value"}`: the record that makes it, a JSON Pointer within that record to what makes it, and the value there as the record writes it: `/effects/<n>` for an `attribute` or `relation` effect, `/effects/<n>/lasts` for its lapse where it happens ([AKASHA-5](../AKASHA-5/SPEC.md#lapses)), and `/attributes/<key>` or `/relations/<n>` for an entity's start before every point, of the relations entries equal to each other the first. A start of another value of the fluent's key is a stop of the fluent and is listed as one, so its `value` shows what the key holds after it. The fluents a proposition reads are those of its `fluent` propositions, the knowing or believing of each `knows` or `believes` with an `entity`, of what it names, and, inside a `knows` of a proposition *p*, knowing the event *p* is a `did` of, where it is one, and the fluents *p* reads, since what is known is true; a `knows` or `believes` without `entity` reads no knowing or believing of its own. An entry for knowing writes `entity` and, in `knows`, the event's id or the proposition as the statement writes it in `that`; one for believing writes the proposition in `believes`. Their changes are the starts and stops of knowing ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)) and of believing ([AKASHA-2](../AKASHA-2/SPEC.md#claims)), not `tells` or `uses` ways, in the entity's personal order: `/participants/<n>` for a `participant` source, `/public` for a `public` one, and `/effects/<n>` for a `learns` or `believes` effect, with `/effects/<n>/lasts` for its lapse; `initial` is `true` where in some history no change lies at or before the instant, so the instant the history gives before the first change, or none, decides. Where the records but the statement allow no history, as when another conflict lies outside the set, or where an implementation does not read the proposition's fluent in time, as when the stages it may be read in are too many to read, the entry is not written. `by` is ordered by `id` and then `field`, each in ascending code point order, and the entries are in the order the proposition holds them and, for one proposition, by branch.

So with `ev_trial` giving `{"kind": "attribute", "entity": "mara", "key": "mood", "value": "angry"}`, the statement `{"fluent": {"kind": "attribute", "entity": "mara", "key": "mood", "value": "calm"}, "at": {"event": "ev_trial", "point": "end"}}` is the whole set, its `points` allow the end of `ev_trial` anywhere, and its `fluents` is `[{"fluent": {"kind": "attribute", "entity": "mara", "key": "mood"}, "at": {"event": "ev_trial", "point": "end"}, "by": [{"id": "ev_trial", "field": "/effects/0", "value": {"kind": "attribute", "entity": "mara", "key": "mood", "value": "angry"}}], "initial": false}]`: what it contradicts is the trial's effect.

Reasons are ordered by their fields in the order the table gives them, and at the checks phase then by the fields of the check in the order its spec gives them, `branch` before them: a string in ascending code point order, a number by value, an array element by element, `null` before any value. `points` is ordered by event, calendar or recurrence id, then an event's own points before its entries' and its entries' before its lapses', entries and lapses by index, then a start before an end and a calendar's start before its eras', eras by name.

### Acceptance

An accepted batch replaces the world with the copy and reports its **impact**: what differs between the world before and the world after. The impact is a JSON object with the seven parts below, each an array of entries, and with `limits_reached` where it reached a limit: some of the work that made it stopped at a resource limit, and `limits_reached` names the limits that stopped it ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)). The ranges of an impact that reached a limit are outer bounds, a truth `"undecided"` in it may be one that raising those limits decides, and the batch it accepts may be one that larger limits refuse. Where the world before is found not to pass the phases, as one written under an earlier version of this specification ([AKASHA-7](../AKASHA-7/SPEC.md#reading-and-changing-the-world)) or accepted under smaller limits ([AKASHA-10](../AKASHA-10/SPEC.md#resource-limits)) may not, its histories are not compared: the impact lists `records` only, and its other parts are empty.

| part | lists | entry |
|---|---|---|
| `records` | every id held on one side only, or whose records before and after are not equal | `{"id", "change", "range"?, "fields"?}`: `change` is `"added"`, `"replaced"` or `"deleted"`; `range` the event's range, for an added event; `fields` the fields that differ, for a replaced record |
| `moved` | every event that exists before and after, either of whose points has a different range | `{"id", "put", "start", "end"}`: `put` is `true` when the batch put the event and `false` when it moved only because of what the batch put; `start` and `end` are each `{"old": <range>, "new": <range>, "change"}` for that point |
| `order` | every pair of events, at least one of them in `moved` or added, whose order differs, or, for an added event, whose order is not `"open"` | `{"a", "b", "old", "new"}`: the order before (`null` when either event is added) and after |
| `age` | every entry of the `participants` of an event the world after holds whose ages at the start of its presence ([AKASHA-8](../AKASHA-8/SPEC.md#events-in-time)) differ before and after, equal entries of the part written once | `{"event", "entity", "stage", "old", "new"}`: the entry's `stage`, `null` where it has none, and the ages ([AKASHA-8](../AKASHA-8/SPEC.md)) of the stage it means before (`null` when the event is new) and after, each `null` where the entity has none there |
| `fluent` | every event that exists before and after, with, for each participant *x* the event has after, each of these whose truth at the event's start differs: every fluent ([AKASHA-5](../AKASHA-5/SPEC.md)) that names *x* and that a record of the world before or after starts or stops by name (an effect's own fluent, with its value for `attribute` and for a `relation` that gives one, or an entity's `attributes` or `relations`) or holds in a proposition; knowing each event or proposition that *x* has a way or a stop of knowing in either world, or that a `knows` proposition of *x* in either world holds ([AKASHA-4](../AKASHA-4/SPEC.md)); and believing each proposition that a `believes` effect of *x* in either world holds as its claim, or a `believes` proposition of *x* in either world holds ([AKASHA-2](../AKASHA-2/SPEC.md#claims)). An event or proposition that is or names ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)) an event only one of the two worlds holds is left out | `{"event", "holds", "old", "new"}`: `holds` the proposition read, `{"fluent": <fluent>, "at": <event>}`, `{"knows": {"entity": <x>, "event" \| "that", "at": <event>}}` or `{"believes": {"entity": <x>, "that", "at": <event>}}`, and its truth there ([AKASHA-2](../AKASHA-2/SPEC.md)) before and after; a relation between two participants is one entry |
| `truth` | every claim and statement whose truth differs, that is new, or that is gone | `{"claim": <name>, "old", "new"}` for a claim and `{"statement": <id>, "old", "new"}` for a statement ([AKASHA-2](../AKASHA-2/SPEC.md)): its truth before (`null` when new) and after (`null` when gone) |
| `open` | every open question that appears or goes away | `{"question", "change"}`: the open question as [AKASHA-6](../AKASHA-6/SPEC.md#open-questions) writes it, and `"opened"` or `"closed"` |

In a world with branches ([AKASHA-9](../AKASHA-9/SPEC.md)), `records`, `moved` and `order` are of the records and of the one world clock, and are listed once. `age`, `fluent`, `truth` and `open` are listed for each branch, each entry holding `"branch": <id>` beside its other fields, and are read over the records and histories of that branch. What a `fluent` entry reads of a participant there is what the records of either world name that hold in the branch, or that say it of the branch with `in`, and what those of each branch name that a chain of crossings in either world joins to it, either way: the participant's crossings, or for a relation those of its `a`. The lines there may share a change, or a value before the first change, so a record of the one bears on the other ([AKASHA-9](../AKASHA-9/SPEC.md#personal-time-across-branches)). Knowing an event that holds in no branch her line passes through, and that no record of these names with her, is left out, as she surely does not know it ([AKASHA-9](../AKASHA-9/SPEC.md#knowing-across-branches)). Where one of the two worlds has branches and the other has none, the one without is read as holding each branch of the other, every record in each. A branch that only one of the two worlds holds is compared with nothing: an entry of it has `null` on the other side, and its open questions are each `"opened"` or `"closed"`. The events of `age` and `fluent` are those of the worlds, whatever branches they hold in, and an entry has `null` on a side whose world does not hold its event in the entry's branch.

Ranges, an event's range and ages are [AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages). Two ranges on one reference calendar differ when their written forms differ, and a world without a reference calendar is compared as if it held the reference calendar of the other world. Where the reference calendars before and after are not equal, `old` is written on the calendar before, and a point's two ranges are compared by the granules their ends name in the units the two calendars share from the first (the longest run of first units with the same names in both): each end is cut to those units and read on the calendar after, and the ranges differ when a cut end differs. An old end whose cut date the calendar after does not hold, or, where the calendars share no unit, any old end that is not `null`, makes the point's `change` `"shifted"`. Otherwise a point's `change` is `"narrowed"` when its new range lies inside the old, `"widened"` when the old lies inside the new, `"shifted"` otherwise, and `null` when its range does not differ.

An entry of `participants` is compared with the one the event before has of the same entity and `stage`, the first such entry with the first, and so on. Where the event before has fewer, `old` is the ages the question `age` ([AKASHA-6](../AKASHA-6/SPEC.md#questions)) gives in the world before for that entity and `stage` at the event's start.

The **order** of two events *a* and *b* is `"before"` when *a* ends no later than *b* starts in every history, else `"after"` when *b* ends no later than *a* starts in every history, and `"open"` otherwise. Only two events held to one instant in every history meet both. A pair is written with the lesser id as `a`.

The **fields that differ** between two versions of a record are its **items** whose values are not equal, each an entry. A record's items are the entries of each of its top-level arrays, each by its position, and the members of its `attributes`, each by its key: each says one thing on its own, as an effect, a participant or the value a key starts with does, and is what a refusal's change and its `constraints` point to. Every other top-level field is one item, and so is an array or `attributes` that only one of the two versions has.

| field | value |
|---|---|
| `field` | a JSON Pointer ([RFC 6901](https://www.rfc-editor.org/rfc/rfc6901)) within the record to the item: `/<name>/<n>` for the entry at position *n* of the array `name`, `/attributes/<key>` for a member of `attributes`, and `/<name>` for any other item |
| `change` | `"added"` when only the new version has it, `"removed"` when only the old one does, `"changed"` otherwise |

`fields` is ordered by the name of the top-level field each item is in, in ascending code point order, and then by position, or by key in ascending code point order. `records` and `moved` are ordered by `id`, `truth` by its claim's name or statement's id, `order` by `a` and then `b`, `age` by `event`, then `entity`, then `stage` with `null` first, and `fluent` by `event` and then `holds` written in the compact form ([AKASHA-7](../AKASHA-7/SPEC.md#text-forms)), compared by code points, each in ascending code point order. `open` is in the order of [AKASHA-6](../AKASHA-6/SPEC.md#open-questions), and an open question appears or goes away when no question of the other world has the same kind and key. Entries that hold `branch` are ordered by it last, after these fields, entries of `age` that all of this leaves together by their JSON text in the compact form, in ascending code point order, and an open question is compared with those of the same branch.

### Dry run

A batch given as a dry run is applied and validated exactly as above, and reports the same refusal or the same impact, but the world is left as it was.

### Revision history

Akasha keeps, for every accepted batch in the order accepted, its rationale, its operations, and the ids its impact's `records` part lists, with their `change`. In a world made by batches from an empty one, applying the kept operations in order to an empty world gives the world as it stood after any accepted batch; an `import` takes the log of its export unapplied ([AKASHA-7](../AKASHA-7/SPEC.md#export-and-import)). A refused batch and a dry run leave no entry.

## Interactions

What a claim and a statement are, and how their truth is computed, is [AKASHA-2](../AKASHA-2/SPEC.md). A statement narrows the histories the records allow, so a batch that contradicts one refuses at the time phase. Points, ranges and histories are [AKASHA-8](../AKASHA-8/SPEC.md).

## Alternatives considered

**One record at a time.** Rejected by the motivation: a single decision of the author's spans several records, and its intermediate states are not meant to be valid.

**Accept and report contradictions as findings.** The world would hold a contradiction until someone fixes it, and every answer computed from it would be unreliable in a way no query could show. So what is surely contradictory is refused.

**Batches tied to a passage of a work, replaced when the passage is rewritten.** Records could be keyed by the scene of a manuscript they came from. But the canon is the history, and works are made from it, outside it ([README](../README.md)). A change is the author's decision about the history, so its unit is the decision, not a scene.

**Report only truth changes.** A change can move every date of a whole year without turning any claim, and the author is left to find it.

**Fluent lines for added events.** The `fluent` part once listed added events too, each fluent from `null` to its truth. A new event then listed every fluent of its participants, and the few lines that mattered were buried among some twenty times as many. An added event is in `records`, and a fluent only changes where there was a value before.

**Top-level fields, with the entities an array gains and loses.** The fields that differ were once the top-level fields, with, for an array whose entries each name an entity, the entities it gains and loses. A change that moves nothing in the histories, such as the value a key starts with dropped by mistake where no event reads the key, showed only as `attributes` changed. Items name the one that differs, and what an array of entities gains and loses is its entries added and removed, so one rule takes the place of two.

**Items paired by what they hold.** The entries of two versions of an array could be paired by content, so that one inserted at the front is one item added and not every entry after it changed. Choosing which entry of the new version is the same as one of the old reads the author's intent, which the records do not give; a position is what the record says, and it is how a refusal's change names an entry.

**Every value that differs, down to its leaves.** A pointer to each innermost value that differs says the most, but an entry inserted at the front of `effects` lists every value of every effect after it, and the line that matters is lost among them, as it was in the fluent lines for added events. An item is the unit that says one thing.

**Knowing as its own part.** Knowing is a fluent ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)), and so is believing, and two parts that list fluents at events would differ only in name.

**Knowing a proposition as one `fluents` entry.** A `knows` of a `did` holds where the entity knows the proposition or knows the event, and one entry could list the changes of both. Two fluents joined by or have no last change of their own: in a history where knowing the event decides, a change of knowing the proposition would be listed as last though it decides nothing. One entry for each fluent keeps `by` the last changes of one fluent.

**Dropping an event frees its effects.** The deletion filter could read an event it drops as making no change either, so that an effect a statement contradicts would bring its event into the set. A change whose event is dropped is free in time and, read as absent, free in value, so it can explain away any statement on its key: every event that changes the key enters the set, thirty ids for thirty changes of a mood, and taking values first and times after ends the same way. Reading dropped effects as absent is not monotone, as a deletion filter needs: dropping an event can let a history exist that keeping it ruled out, and the reverse. The set stays one of time constraints, and `fluents` names the changes a statement contradicts.

**Report every minimal conflicting set.** There can be many, and finding them all grows exponentially with the records involved. One set, found in a fixed order, is enough to act on, and is the same for every implementation wherever no limit stops a search.

**Answers held to the range read.** An answer could be held to the range of integers a record gives, refusing or rounding a value past it. A value computed from integers read can lie past it wherever counting moves to a finer unit or adds, so an exact range ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)) of a world every record of which is in range could not be written.

**Integers past that range written as strings.** A reader that holds numbers as IEEE doubles would keep them exact, but one field would hold a number or a string by the size of its value, and every reader would take both.

## Notes

**Note.** The deletion filter solves the time network once per record that adds a constraint, so a refusal costs that many solves more than an acceptance. It is paid only on refusal.

**Note.** A refusal whose set holds a statement that reads a fluent, knowing or believing names the changes it contradicts, which may lie outside the set: an effect is no time constraint, so the event that makes it is in the set only where its time is. `points` reads the rest of the set, as it shows how the record's own constraints meet the others'. `fluents` reads every record but the statement, since over the rest of the set alone an event outside it is free in time, and every change of the key could be last; its changes then are those the world without the statement leaves possible, and a change that cannot be last there, such as one an earlier event surely follows, is not listed. Each entry costs one solve for each change of the fluent, one for each lapse, and one for `initial`, more where the stages it may be read in are several, again only on refusal.

**Note.** The shape phase exists because a malformed record that passes is found later by whoever reads it. An `involves` written as a list of plain ids instead of objects, once accepted, fails in every question that reads it afterwards.

**Note.** The impact report is what keeps a revision honest. A watchman's patrol made an hour shorter may turn his alibi from true to open. Nothing is contradictory, so nothing refuses, and the author would not know. A change made in one go can carry something the author did not mean, and how far it reaches matters as much as whether it is accepted. Moved ranges show a reach that no truth value does, such as an embezzlement moved by three days carrying a resignation, a journey and a reunion into the next month. The `fluent` part shows what holds for a while and moves with it: a batch may turn whether an insignia is its owner's at the moment of some event from false to true where no claim or statement holds that fluent, and a funeral moved two weeks later can carry the dismissal that ends a stewardship past an audience the steward attends. Knowing and believing are listed there as fluents of the participants: a change that makes someone know a thing at an event would otherwise show only where a claim reads it. Whereabouts have no part of their own: their changes show through `truth`, the `open` part (`way`) and the checks phase.

**Note.** Whoever writes records for the author is expected to run a revision as a dry run first and show its impact before applying it. That is a practice of the tools around Akasha, so no rule here requires it.

**Note.** A record reads what it names, by its id or by an event selector, which reads the events it picks ([AKASHA-5](../AKASHA-5/SPEC.md#effects)), and what a form of it ranges over: a `text` without `truth` every record holding the same string, a place a `location` effect moves, or whose `within` names a place that may not exist, every place and every route, a value of a calendar, or a date of an era, that starts at a point of the histories that point, and a `knows` or `believes` without `entity` that a statement, a `learns` effect or a `uses` entry asserts every entity. Branches, and calendars that start at a fixed instant, are read by every record. The other records fall into **parts**, each the records a chain of such readings joins, and the histories of one part combine with those of every other freely. So a batch changes only the entries of `age`, `fluent`, `truth` and `open` that read a part holding a record it puts or deletes, in the world before or the world after, and the impact need read no other. A claim with a `knows` or `believes` without `entity`, and knowing a proposition that holds one, reads every part, and knowing a `public` event reads the event's part. A batch may change any entry where it puts or deletes a calendar or a branch, or where a history of either world is not found, as `open` needs one found on each side ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). `moved` and `order` compare points that may lie in different parts. The proof is in [proof/PROOF.md](proof/PROOF.md#4-the-histories-are-a-product-over-the-parts).

**Note.** RFC 8259 leaves the range of numbers to the reader, and a reader that holds them as IEEE doubles keeps every integer of that range exact, so a record means the same to every such reader. An integer Akasha writes may lie past it, so a program that reads answers takes integers as exact integers.

**Note.** In standard terms, a history is a model of the records, `open` is the indeterminate value of supervaluation over the histories, `undecided` is a solver's `unknown`, and a minimal conflicting set is a minimal unsatisfiable subset (MUS) taken by record.
