# AKASHA-9: Branches

Status: draft

## Summary

A world may hold more than one course of its history: the past a time traveller changed and the past she left, each loop a regressor lives through, the ways a history forks. Each course is a **branch**, as in branching time. This spec gives the record that names a branch and what holds in each: an event, a recurrence or a statement says which branches it holds in, and what the world is made of, its calendars, entities, places, routes and rules, is shared by every branch. World time is one clock for all of them, and each branch is checked and answered as a world of one course. An entity is one entity in every branch, and its own time passes from one branch to another only where a stage of it is started `from` a stop in another, so the one who crossed remembers what the records of both courses gave her, and keeps what she knew, believed and was before any record of a change, and nobody else does unless a record says so. A world with no branch record has one course and means what it meant.

## Motivation

In round 13 a woman went back to 2009 twice. On the first trip her mother died in the fire as before; on the second she fitted an alarm, and her mother lived to 73. Both pasts are the story's: the woman remembers the funeral, and she has her mother's birthday dinner in 2041. One history cannot hold a mother who died in 2009 and a mother who is 73 in 2041, so the recorder split the woman and her mother into an entity per course, which switched off every check between the selves and gave two people for one in `find` (round 13 #11 to #15). In round 12 a regressor lived the same months again and remembered the loop before; the recorder gave each loop its own calendar, which counts the same world time and so cannot hold two courses (#10 to #12). In round 16 a campaign ran two courses side by side from a vote in 1950, with a door between them in 2024.

Akasha computes ages, knowing, whereabouts and truth, so it has to say which course each is read in. Without a rule two implementations would disagree on whether an event recorded once happens in both courses, on whether the one who crossed knows what she saw in the other, and on what a line about the other course means.

## Rules

### The branch record

| field | value |
|---|---|
| `type` | `"branch"` |
| `id` | the record's id |
| `summary` | optional string: the course, in the author's words |

A world **has branches** when it holds a branch record, and each branch record is one branch. Akasha computes nothing from `summary`, nor from how the branches came to be, which one replaced which, or whether one still goes on: that is the world's own law, kept as text in a rule ([AKASHA-5](../AKASHA-5/SPEC.md#rules-open-questions-and-branches)). A world with no branch record has one course, and every rule of the live set reads in it as it does without this spec.

### What holds in a branch

An event, a recurrence, a statement and a route may hold `branches`, a non-empty array of branch ids, each once ([AKASHA-5](../AKASHA-5/SPEC.md), [AKASHA-2](../AKASHA-2/SPEC.md#statements), [AKASHA-11](../AKASHA-11/SPEC.md#routes)), and then **holds** in the branches it names. Without `branches` it holds in every branch, and so does every record of another type: calendars, entities, places, rules, open questions. What differs between branches differs through events, and how soon one gets between places through the routes that hold there: a bridge built in one course is a route of that course.

An event that holds in more than one branch is one event in each: it has one place in world time and the same participants, `involves`, `uses` and effects, and for an event with `others`, each history has the same entities take part beyond its list in each, in the same stages and roles ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). A stage takes part in it only where it could have been there in each of these branches: one whom the records keep from it in one of them took part in none, and one who took part was there in each ([proof/PROOF.md](proof/PROOF.md#8-who-took-part-in-an-event-of-several-branches-was-there-in-each)). An event that happens otherwise in another branch is another event. A reference without `stage` in an event that holds in several branches ([AKASHA-8](../AKASHA-8/SPEC.md#references-to-an-entity)) means one stage, the one begun by the same start, in every branch the event holds in that has a stage of the entity: each history picks once for all of them, and so for a stop without `stage` there. So a choice one branch leaves open and another decides is decided for both, and two branches that each decide it for a different stage, or that share no stage of the entity, leave no history. In a branch that has no stage of the entity the reference means none there, and its record gives the entity nothing in that branch: a dye on market day, in both courses, colours no hair in the one she was never born in. One who takes part in an event, is put at a place by it, tells or acts on something in it, or has a stage ended by it needs a stage in each branch it holds in: a flood of both courses that drowns a girl born in only one is written as an event in each.

A `stage` that names a start whose event does not hold in a branch means no stage in that branch. An event with `occurrence_of` holds only in branches its recurrence holds in; any other refuses at the reference phase of [AKASHA-1](../AKASHA-1/SPEC.md).

### Histories

A history gives every point of every event one instant, whatever branches the event holds in: world time is one clock for every branch. The time constraints of each record hold in each branch it holds in, all over that one placement, so a shared event has one place in world time, and a constraint made in one branch narrows where a shared point may lie in all of them. In each branch a history also fixes, over the records that hold there, what else they leave open ([AKASHA-2](../AKASHA-2/SPEC.md#truth)), and every statement that holds there is true there. The **histories of a branch** are the histories read in it, and the truth of a proposition in a branch is its truth across them ([AKASHA-2](../AKASHA-2/SPEC.md#truth)).

### Checking

The phases of [AKASHA-1](../AKASHA-1/SPEC.md) read branches so:

| phase | in a world with branches |
|---|---|
| `shape` | each count the live set gives per entity, at most one start of a first stage and at most one start in one event ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)), is counted in each branch over the records that hold there, and its reason names the branch |
| `reference` | as in one course, and a `from` as Stages across branches gives |
| `time` | one placement meets the time constraints of every branch at once, so a branch that can have no history leaves none; a reason lists the branches its record holds in |
| `checks` | each check runs in each branch, over the records that hold there and the stages read there, and its reason names the branch it fails in |

The fields that carry the branch are [AKASHA-1](../AKASHA-1/SPEC.md#refusals)'s.

### Stages across branches

A stage ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)) is **in** each branch its start's event holds in, and a first stage whose start is not recorded is in every branch, except as Existing only in some branches gives. A stage as read in one branch it is in is a **reading**. What belongs to a stage, its stop, the events it holds, its stays, and the ways and changes that count in it, is read in each branch over the records that hold there, so one stage may stop in one branch and run on in another: the mother's first stage stops at the fire in the branch her daughter left and runs on to 73 in the other.

A start continues each stop it is `from`, in each branch *b* its event holds in, as read in *b* where the stop's event holds in *b*, and otherwise as read in the one branch the stop's event holds in. Where the stop's event does not hold in *b* and holds in more than one branch, the start refuses at the reference phase: moving the start or the stop into fewer branches says which. The reading, in that branch, of the stage the stop belongs to is a **predecessor** of the start's reading in *b*, and a reading's **predecessors** are those and their predecessors. One stop may be continued differently in different branches.

In each branch, each stop that holds there belongs to one stage in that branch that holds its event: the one its `stage` names, or else one each history picks. A reading has at most one stop, and no reading is among its own predecessors. Each of these is a time constraint. In a world of one course they are the graph of [AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time).

A reading's predecessors may hold another branch's reading of a stage that also has a reading in its own branch. A traveller's first stage, read in the branch she left, stops at her departure and is the predecessor of her arrival in the new branch, while the same stage read in the new branch runs on. The two readings are separate: neither knows what only the other came to know.

### Personal time across branches

A reading's personal time ([AKASHA-8](../AKASHA-8/SPEC.md#personal-time)) is read along its predecessors, through every branch they pass: at its start it continues the greatest of its predecessors' personal times at their stops, and its origin is the start of the first stage it continues through its predecessors, or of its own stage where that is a first stage, or the instant a history gives where that start is not recorded.

A reading's **line** is its predecessors, itself, and the readings of its own branch that have it among their predecessors, and its **past** is its predecessors and itself. What [AKASHA-8](../AKASHA-8/SPEC.md#personal-time) reads in an entity's personal order, its knowing, believing and fluents, a reading reads over its past: each way, stop and change counts in the reading it belongs to, and the personal times of the readings of the past are compared. In a world of one course these are the line and the past of [AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time). A reference that means the entity out of world time in a branch reads, of the readings there whose stop is not later than the instant, one that none of the others has among its predecessors, as [AKASHA-8](../AKASHA-8/SPEC.md#personal-time) reads a stage, counting only a `from` of a start that holds in that branch. Where no stop is that early, it reads one of the readings there that has none of the others there among its predecessors, run back with world time from its start. Where more than one is so, each history picks one in each branch.

The value a history gives a fluent before its first change ([AKASHA-5](../AKASHA-5/SPEC.md#fluents)) it gives in each branch, and a reading reads the one of the branch its line begins in, that of the predecessor with none before it, or its own where it has none: she who was red-haired as she left is so where she arrives, until a change on her line. Where predecessors begin in more than one branch, each of them gives its value before every change, and a value holds there only where every one of them gives it, as a start of another at the same personal time leaves it stopped.

### Knowing across branches

In a branch, the ways and stops of knowing ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)) are those the records holding there give, each counting in a reading in that branch, so a `public` event is a way of knowing only in the branches it holds in. A reading knows by these and, along its line, by those of its predecessors in the branches they are read in: a regressor knows his first loop in the second, and the woman who came back knows the funeral of the branch she left. What a history gives a reading through no recorded way ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)), of knowing and of believing, it gives in the branch the reading is of, of a proposition where it holds in that branch, and it counts along the line as the ways do: she who acted on the funeral before she left, with no record of how she knew, knows it where she arrives. A reading believes ([AKASHA-2](../AKASHA-2/SPEC.md#claims)) the same way, by the `believes` effects of the records holding in its branch and, along its line, by those of its predecessors in the branches they are read in.

An event that does not hold in a branch is known there only along predecessors, or by a way the records of that branch give, such as a `learns` of it, from the one who crossed or by any other means ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)). No history gives a reading of that branch an instant of coming to know it through no recorded way ([AKASHA-4](../AKASHA-4/SPEC.md#knowledge-in-one-history)), so one with no predecessor in a branch it holds in, and no such way, surely does not know it there: the friend who stayed does not know a departure of the branch the traveller left, and a girl of the second loop does not know the first, with no statement needed.

Such an event may still be named in a claim, a statement or a question asked in that branch. `did` of it is `false` there, since it did not happen in that branch ([AKASHA-2](../AKASHA-2/SPEC.md)). Its points are instants of the one world clock, so the time propositions and `order` read them in any branch. What holds of it in the branch it holds in is said with `in` ([AKASHA-2](../AKASHA-2/SPEC.md)).

A proposition known in a branch ([AKASHA-4](../AKASHA-4/SPEC.md#ways-of-knowing)) is read in that branch, whether it is known by the records of that branch or along predecessors, so what one learned in the course she left and does not hold in the one she comes to she does not know there, and a `learns` or `uses` that asserts it asserts it there. Knowing what holds in another branch is knowing a proposition with `in`, such as `{"in": "h0", "holds": {"did": {"event": "ev_mother_dies"}}}` for the traveller of the Notes who arrives in `h1`, where her mother's death did not happen.

### Existing only in some branches

An entity's first stage whose start is not recorded reaches back without end ([AKASHA-8](../AKASHA-8/SPEC.md#stages-and-personal-time)) only where no branch holds a start of a first stage of it. An entity whose first stage has a start in some branch has no first stage in a branch where no such start holds: it began in another branch, and exists in this one only in stages started `from` a stop. Where it has no stage in a branch at all, an `age`, `lived`, `located`, fluent, `knows` or `believes` of it is `false` there. So does a place, whatever the places around it do there.

### Questions

How a question names a branch and what it answers in a world with branches is [AKASHA-6](../AKASHA-6/SPEC.md#branches). What a batch moves in each branch is the impact of [AKASHA-1](../AKASHA-1/SPEC.md#acceptance).

## Interactions

The `branch` record and the `branches` field are of the forms of [AKASHA-5](../AKASHA-5/SPEC.md). Stages, references, the line and personal time are [AKASHA-8](../AKASHA-8/SPEC.md), read in each branch as above. Truth in a branch, the `in` proposition and `did` of an event are [AKASHA-2](../AKASHA-2/SPEC.md). Ways of knowing, `public` and event selectors are [AKASHA-4](../AKASHA-4/SPEC.md). Validation, refusal reasons and the impact per branch are [AKASHA-1](../AKASHA-1/SPEC.md), and questions per branch [AKASHA-6](../AKASHA-6/SPEC.md).

## Alternatives considered

**A tree with branch points**, each branch holding its parent's events before its point. Membership would follow the order of events in world time, which the records may leave open; an event after the point that both branches share, such as the fire both of the traveller's nights hold, would have to be copied; and Akasha computes nothing from the tree. Membership is written on the record instead.

**Without `branches`, the first branch only.** The shared past, most of a world, would need every branch named on every record.

**A route's period read in its branch**, so that a route open only after an event allows no instant in a branch where the event does not hold. An anchor is an instant of the one clock everywhere else, in propositions and in order, and one field would read it differently. A route of one course says so with `branches`, as an event does.

**An order of versions, a branch replacing another**, as in hypertime. Nothing would be computed from it, and the order a story needs, what the one who crossed lived first, is her personal time.

**Separate entities per branch**, as round 13 recorded the traveller and her mother. It switches off every check between the selves (round 13 #14) and splits one person in `find`.

**A calendar per loop**, as round 12 recorded the loops. A calendar counts the same world time as every other, so it cannot hold two courses.

**An event of another branch known nowhere else but along predecessors.** An event of one branch would then be unknowable in another even when the one who crossed tells it. In round 16 a mother learned in one course that her daughter had come through the door, an event of the other course, and the record said so with a `learns` (#7).

**A line about the other course as text.** In round 16 a woman who crossed said, truly, "over there the water never rose", and a reporter wrote what happened in the other course; read in their own course every such line came out a lie (#8, #19). `in` names the course a proposition is read in.

**Every entity in world time in every branch, but where `exists` stops it.** A diary made in one course and carried into the other always existed in the second, at age 0 in 2020 (round 16 #9).

## Notes

**Note.** A changed past. The arrival of the second trip and what then happens differently go in the new branch, and what the old course had after it and the new one lacks goes in the old branch; everything earlier in world time, and whatever happens the same in both, holds no `branches`. The crosser's own past that lies later on the world clock, such as the 2041 morning before her second trip, holds in the branch whose course has it. An event that starts before the change and goes on differently is two events, one per branch: the night's sleep, broken by the knock in the new branch. Round 13's chapter 3 in this shape:

```
{"type": "branch", "id": "h0", "summary": "The fire kills the mother; the daughter travels twice in 2041"}
{"type": "branch", "id": "h1", "summary": "The second traveller fits an alarm; the mother lives"}
{"type": "event", "id": "ev_mother_dies", "branches": ["h0"], "summary": "...", "effects": [{"kind": "exists", "entity": "mother", "ends": true}]}
{"type": "event", "id": "ev_depart_2", "branches": ["h0"], "summary": "...", "effects": [{"kind": "exists", "entity": "seoha", "ends": true, "stage": "ev_return_1"}]}
{"type": "event", "id": "ev_arrive_2", "branches": ["h1"], "summary": "...", "effects": [{"kind": "exists", "entity": "seoha", "from": "ev_depart_2"}]}
```

`ev_arrive_2` holds in `h1` only and `ev_depart_2` in `h0` only, so the arriving stage continues the departure as read in `h0`. The mother, one entity, is dead in `h0` and 73 in `h1` in 2041.

**Note.** Regression. Each loop is a branch, and the world before the loop, with what happens the same in every loop (the market day, the collapse), holds no `branches`. The regressor's start in loop *n* + 1 is `from` his stop in loop *n*: in round 12, his waking in `l2` is `from` his death in `l1`, so he knows the first loop, and the girl who lives both loops knows only the one she is read in. Which shape a story has is the author's choice: the same records in one course read as a traveller going back, with two of him that morning, and only what others remember tells the two apart.

**Note.** Remembering both presents. Where the traveller becomes the self of the new branch, the new branch's first stage stops at her return, her arriving stage continues, and a `learns` of every event that names her gives her the new branch's life:

```
{"type": "event", "id": "ev_return_2", "branches": ["h1"], "summary": "...",
 "effects": [{"kind": "exists", "entity": "seoha", "from": "ev_recall_2"},
             {"kind": "exists", "entity": "seoha", "ends": true, "stage": "ev_born_seoha"},
             {"kind": "learns", "entity": "seoha", "stage": "ev_return_2", "of": {"entity": "seoha"}}]}
```

The return holds a start and a stop of one entity, so every reference to her in it names its stage. Its own effects name her, so she also comes to know the return itself, at its end. How a world merges selves is its own law: another may keep both, or end the arriving one.

**Note.** Routes of a fork: a branch per route, with the common route holding no `branches`.

**Note.** In the probes the design rests on, round 13's chapter 3 and round 12's loops were recorded again with one traveller, one mother and the loops as branches: 115 of 125 checks, all 14 questions and 12 of 13 refusal probes came out as expected, and of the rest none was a gap of this design. Round 16, recorded again on its rules, had every batch accepted at the first try and 86 of 87 checks as expected, the one left being the change the author meant; ten `learns` written by hand to give the crossers what they had seen were no longer needed. These were runs of one prototype, not cases.

**Note.** Tagging the old course after the fact is a put of each of its records again with `branches` added: 14 records in the probe of round 13. A batch operation that changes one field would serve every record type, not only branches, and is left until a round asks for it.

**Note.** Adding a branch puts every event without `branches` in it, so what the new course lacks has to be tagged to the old one. A contradiction refuses and names its records; an old event that contradicts nothing, such as a funeral, stays in the new branch until it is tagged, and shows in that branch's answers.

**Note.** Checking grows with the number of branches times the records each holds, since every check, stage and way of knowing is read in each branch, while the time network stays one and grows only with the records.

**Note.** Nothing protects the shared past. Akasha has no branch point, so an event tagged to one branch at a date before the courses parted is accepted (round 16 #20). Listing a branch's events before a date shows such a slip.

**Note.** A thing carried across, such as a diary taken through a door, is a participant of the crossing, not in its `involves`: `involves` does not ask its entity to exist, as a funeral involves the dead, so only a participant entry holds the thing's stage to the event and puts it where it is carried (round 16).

**Note.** A `tells` or a `uses` of an event in a branch it does not hold in rests on a coming to know that only a predecessor or a recorded way there can give, since no history gives a reading of that branch one through no recorded way; without either, the records leave no history.

**Note.** A `lived` proposition whose two anchors lie in readings of different branches, such as "his own time includes the first loop", has no form yet. It is said from a point both readings share.

**Note.** A place that lies in another place in one course only is moved there by an event of that course ([AKASHA-11](../AKASHA-11/SPEC.md#whereabouts-in-one-history)). A route's `period` anchored on an event of one branch reads that event's instant on the one world clock, and so allows the route in every branch from then. No round has met it; it is decided when one does.
