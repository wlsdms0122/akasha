# The impact of a batch

An accepted batch reports what differs between the world before and the world after. The solver has the histories of both worlds and could ask each of them everything. It asks only what a changed record can reach. This page proves that an entry it leaves out is the same in both worlds, that each part of an impact lists what the spec says, and that a proposition is told by what it says and not by how it is written.

## Notation

- `W` is the world before the batch and `W'` the world after.
- A record is **touched** where the batch puts it, unless it is equal to what it was, or deletes it.
- A **part** is a class of records under the chains of records that read one member of a history, as in [the proof beside the spec](../../spec/AKASHA-1/proof/PROOF.md#4-the-histories-are-a-product-over-the-parts). `K` are the branches and the calendars that start at a fixed instant, which join nothing.
- A **group** is a class of `RecordParts`.
- A record is **reached** where the solver reads its entries.
- An event is **held** on a side in a branch where the world is read in the branch and the event holds there.

What an impact lists is given by [the spec](../../spec/AKASHA-1/SPEC.md#acceptance).

## 1. A field no history reads

**Claim.** Where every touched record is a replaced one that differs in fields for people alone, the impact is its `records` part. Such a record reaches nothing in any batch.

**Proof.** The fields left out are the `summary` of an event, a recurrence or a branch, the `name` and `aliases` of an entity, the `text` of a rule and the `epoch` of a calendar. No rule that gives a condition on a history, or an entry of the other parts, reads them. So the two worlds have the same constraints from that record, and every reading of a history gives the same with either version. The type of a record is a field that is read, so a record that changes its type reaches. ∎

## 2. The groups hold the parts

**Claim.** The groups of `RecordParts`, taken over the records of `W` and `W'` together, are unions of parts of `W`, and unions of parts of `W'`.

**Proof.** The groups are the classes of a union-find (Tarjan, "Efficiency of a good but not linear set union algorithm", 1975), so it is enough that two records that read one member are joined by a chain. Take the rows of [the table beside the spec](../../spec/AKASHA-1/proof/PROOF.md#4-the-histories-are-a-product-over-the-parts).

- *An id.* A record is joined with each record it names, but for those of `K`. So all that name one entity are of one group, and with them all that is said of its stages, stays and knowing.
- *An event selector.* One that names an entity or a place picks events that name it, or a place in it, and these name each other up to it. One that names neither is joined with every event.
- *A text without `truth`.* The first record that holds it is joined with each other one that does, by the string.
- *A calendar that starts at a point, or an era.* A record that holds a value of such a calendar names it, or, for an era, holds a date with `era`. Both join. The set of fixed calendars is built up from the reference calendar, one calendar at a step, as the spec's proof does.
- *A place that moves.* It is joined with every route. Where a `location` effect moves it, or the place its `within` names may not exist, its position may be any place, and it is joined with every place as well.
- *A `knows` or `believes` without `entity`* in what a record asserts is joined with every entity.

A chain in either world is a chain over both. ∎

Taking both worlds at once can only join more. A batch that joins two parts, or parts one in two, so reaches all of both.

## 3. What is left out is the same in both worlds

**Claim.** Let some history of `W` and one of `W'` be found, and let no record of `K`, no calendar and no branch be touched. An entry of `age`, `truth` or `open` that the solver leaves out has one value in both worlds. So has an entry of `fluent`.

**Proof.** By claim 2 the group of a record that is not reached holds no touched record, so neither do the parts in it. [The proof beside the spec](../../spec/AKASHA-1/proof/PROOF.md#5-an-entry-a-batch-changes-reads-a-part-the-batch-reaches) then gives one value in both worlds to each entry that reads those parts alone. It is left to see which entries read others.

- *`age`* reads the event, its entry and the entity, which the event names.
- *`truth`* of a statement is `true` wherever it holds. That of a claim reads what the claim names, and where the claim ranges over every entity, every entity. A record with such a claim is always reached.
- *`fluent`* reads a participant of the event, which the event names, and a topic. A topic is a fluent, an event or a proposition that a record names together with the participant, so it is of the group of the event. Two topics are not. A `public` event is known to every entity, whether a record says so or not, so where that event is reached the topic is read at every event. Knowing a proposition that holds, at any depth, a `knows` or `believes` without `entity` reads every entity. So it is read at every event where a record reached is an entity of either world. Where none is, the group of no entity is reached. Nor is the group of what such a proposition names, as a record names that together with a participant. What an entity knows or believes of it reads these groups alone, so it is the same in both worlds. Believing such a one does not, as it asks what is believed and not whether it holds.
- *`open`.* A question of a record is read where the record is reached. The `source` and the `route` questions weigh several records against each other and are read in the whole of both worlds. ∎

Where a calendar or a branch is touched, or no history of one world was found, every record is reached and nothing is left out. The second is needed. Where a component is not known to have a history, a truth in every other may be given as `undecided` on that side.

## 4. The parts read from one clock

**Claim.** `moved` holds the events of both worlds either of whose points has two ranges that differ, with the change the spec names. `order` holds the pairs the spec names.

**Proof.** `MoveReader` compares every event that both worlds hold, and `OrderReader` every pair with an event that moved or is new, so no part is left out here.

*Ranges.* On one calendar two ranges differ where their written forms do. An end is compared by its granule of the last unit, and granules are in order as their numbers are. So one range lies inside another exactly where neither of its ends passes that of the other, an absent end being passed by none and passing every other. Across two calendars an old end is read as numbers in the units both share from the first, and carried to the calendar after. Where that calendar has no such granule, or no unit is shared, the change is `"shifted"`. The new end is cut to the same units. Lists of numbers from the coarsest unit on are in order as the granules are, so the comparison is the same one.

*Order.* `"before"` is read first, and holds where the least distance from the end of the one to the start of the other is at least 0. The least is the one over all histories, as far as [the search](search.md#9-where-a-range-and-a-length-are-exact) gives it exactly. A pair with a new event is written where its order is not `"open"`, and any other where its two orders differ. ∎

## 5. The parts read in each branch

**Claim.** In each branch of either world, each entry the spec names is compared once, with an absent value on a side where the event or the record is not held.

**Proof.** The branches are those of the two worlds together, or the one without a name where neither has any. A world without branches is read in each branch of the other through its one reading. A world with branches that lacks this one is not read in it, and its side is empty.

*Ages.* `AgeReader` goes over every event of the world after and every entry of its `participants`. The entry before is the one with the same entity and `stage` that has as many such entries ahead of it. Where the event before has fewer, the entity and `stage` are read at the event's start, as the question `age` reads them. The ages of an entry are joined over the stages it may mean, each over the histories in which it means it, and so are the ages over all histories in which it has any. The event need not be held in the world after: an event that left the branch has no ages after, and is listed where it had some before.

*Truths.* `TruthReader` holds, for each side, the claims and statements of the branch by name, and goes over the names of both. A name one side lacks has no value there, so a new claim and a claim that is gone are listed. A statement is `true` where it holds, as every history meets it.

*Open questions.* `OpenChangeReader` lists each question of one side with none of its kind and key on the other. ∎

**`fluent`.** `FluentTopicReader` gathers for each entity and branch what the records of one world name that hold in the branch, or that say it of the branch with `in`: the fluent of each effect and of the entity's own `attributes` and `relations`, the fluents each proposition holds at any depth, each event and proposition the entity has a way or a stop of knowing or that a `knows` of it holds, and each it believes by an effect or that a `believes` of it holds. A selector gives every event it may pick in some history. A topic that names a record only one world holds is left out. These are the cases of the spec's row.

`FluentTopicTable` joins the names of both worlds, and then reads in a branch those of each branch joined to it. Two branches are **joined** by an entity where a chain of branches leads from the one to the other, each next to the last with a reading of the entity, in either world, in the one whose line passes through the other. A fluent is joined by the entity on whose line it is read, and knowing and believing by the one who does. A change, a way or a stop on a line in *b* is named by a record of a branch the line passes through, and two lines share a first value, or an unrecorded instant, only where both pass through its branch. So a topic that is named in no joined branch has nothing recorded on such a line in either world, and nothing recorded elsewhere narrows it. Knowing an event is left out where the event holds in no branch the lines in *b* pass through and no record of these names it with the entity: by [the proof on knowing](../../spec/AKASHA-9/proof/PROOF.md#6-what-one-knew-by-no-recorded-way-goes-with-her-and-with-nobody-else) it is `false` in both worlds.

Each is read at each event that both worlds hold, for each participant the event has after, and is listed where the two truths differ. ∎

## 6. One entry for one proposition

**Claim.** Two written forms of [the same proposition](../../spec/AKASHA-2/SPEC.md#propositions) give one entry of `fluent` for one event and branch, and one open question. The entries and their order do not rest on the order in which they were found, but for the form written.

**Proof.** A `FluentTopic` of a proposition is equal to another where the propositions are, whatever text each was read from. That is an equivalence, so topics fall into classes, and of each class the first met is kept and the others passed over. The truth of an entry is that of its proposition, so it is the same for the whole class. The form written is that of the world before where it has one, and there of the least id. An open question is told from another by its kind and its key, and a proposition in a key is compared in the same way.

Entries are ordered by the fields the spec gives, and entries of `age` those leave together by their text. Two entries of `age` that all this leaves together are equal, and one is kept. So the list is the same however it was gathered ([the order of a list](../../spec/AKASHA-6/proof/PROOF.md#1-the-entries-of-a-list-have-one-order)). ∎

A `relation` between two participants of one event is a fluent of each. `FluentReader` writes each proposition once for an event and branch, so it gives one entry.

## 7. What a kept search may stand for

**Claim.** A search that a `SearchMemo` keeps is given again only for the same network under the limits of the same work. So reading two worlds in one command gives what reading each alone does.

**Proof.** A memo belongs to one network, and holds what was found together with the `ResourceLimits` it was found under, compared as one object. Under others it is dropped. What a search says is a function of the network and the limits, and the limit it stopped at was recorded in them the first time. ∎

## What it rests on

| assumption | kept by |
|---|---|
| A record names what it reads, or is joined by a rule of claim 2 | `RecordParts`, `RecordPartsTests` |
| The fields for people are read by no rule | `RecordForm`, `Entity`, `Event` |
| Both worlds pass the time phase, or `records` alone is written | `CanonValidator`, `WorldHistory` |
| Truths, ranges and ages are those of the histories | `Supervaluation`, `History`; [the search](search.md) |
| Topics are the ways of knowing the specs give | `KnowingWayReader`, `FluentTopicReader` |
| The lines of an entity's readings in a branch, and the branches they pass through | `StageMap` |

## Not proven

- That the rows of claim 2 are all there are. They are a reading of the rules of each form, and a form added to them needs its row.
- That what an impact lists is exact past a limit. The ranges are then outer bounds and a truth may be `undecided`, and the limit is named.
- That groups are as small as parts. A place that moves is joined with every route, and one with a free position with every place, so a batch in such a world may read more than it can change.
