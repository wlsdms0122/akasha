# Proofs of AKASHA-1

This page proves what [AKASHA-1](../SPEC.md) claims of every world and every batch: that a refusal names a minimal conflicting set, that the kept operations give the world, and which entries of an impact a batch can change. It binds nothing and decides nothing. A sentence here that is at odds with the spec is wrong here.

## Notation

- `W` is a world, a set of records. `W'` is the world a batch leaves.
- A history gives a value to each of its **members**: every point ([AKASHA-8](../../AKASHA-8/SPEC.md#points)), the starts of calendars and eras and the first points of recurrences among them, and everything else [AKASHA-2](../../AKASHA-2/SPEC.md#truth) has a history fix.
- A **condition** is a time constraint. Its **makers** are the records that make it, one or more.
- `H` is the set of the histories a world allows.

## 1. The deletion filter gives a minimal conflicting set in one pass

Of [Validation](../SPEC.md#validation): the set a time refusal names is a minimal conflicting set, found by dropping each record once.

Let `T` be the records that add a time constraint. For a subset `S` of `T` let `C(S)` be the conditions all of whose makers are in `S`, and `H(S)` the histories that meet every condition of `C(S)`. `S` is **conflicting** where `H(S)` is empty. The filter takes the records `r1, ..., rn` of `T` in the order of their ids. It starts from `S0 = T`, which is conflicting, as the batch refuses. `Si` is `S(i-1)` without `ri` where that is conflicting, and `S(i-1)` otherwise. It gives `M = Sn`.

**Claim.** `M` is conflicting, and every proper subset of `M` allows a history.

**Lemma (monotone).** If `S` is a subset of `S'`, then `H(S')` is a subset of `H(S)`. By the rule, dropping a record removes every condition it makes, alone or with another record, and nothing else: its points stay, and so does what it gives that is no time constraint. So the members of a history, and what the conditions left say of them, are the same for `S` and `S'`, and `C(S)` is a subset of `C(S')`. A history that meets all of `C(S')` meets all of `C(S)`. ∎

**Proof.** Each `Si` is conflicting: `S0` is, and a record is dropped only where what remains is. So `M` is. Let `S` be a proper subset of `M`, and `ri` a record of `M` that `S` lacks. The filter kept `ri`, so `S(i-1)` without `ri` allows a history. `M` is a subset of `S(i-1)`, so `S` is a subset of `S(i-1)` without `ri`, and by the lemma `S` allows that history. ∎

So a record kept once need not be tried again, though records after it are dropped. Each step is decided by the order of the ids and by whether a history exists, so the set is the same for every implementation that decides each step.

The set is a minimal unsatisfiable subset taken by record, and the filter is the one of Chinneck and Dravnieks ("Locating minimal infeasible constraint sets in linear programs", ORSA Journal on Computing 3, 1991). It needs the lemma and nothing else of the constraints.

## 2. The kept operations give the world

Of [Revision history](../SPEC.md#revision-history): in a world made by batches from an empty one, the kept operations, applied in order to an empty world, give the world as it stood after any accepted batch.

Let `W0` be the empty world, `bi` the operations of the accepted batch `i`, and `Wi` the world after it.

**Proof.** What an operation leaves is a function of the copy it is applied to and of the operation alone: a `put` leaves the copy with its record under its id, a `delete` leaves it without that id ([Batches](../SPEC.md#batches)). So what a list of operations leaves is a function `a(b, W)` of the list and the world. An accepted batch replaces the world with the copy ([Acceptance](../SPEC.md#acceptance)), so `Wi = a(bi, W(i-1))`. A refused batch and a dry run change no world and keep no operations. Replayed, `b1` meets `W0`, and if the operations up to `b(i-1)` have given `W(i-1)`, then `bi` meets `W(i-1)`, the world it met when it was accepted. So it is not refused at any operation, and it gives `Wi`. By induction this holds for every `i`. ∎

Records are the same here when they are equal ([JSON values](../SPEC.md#json-values)). An `import` takes the log of an export as it is and applies none of it ([AKASHA-7](../../AKASHA-7/SPEC.md#export-and-import)). So the claim passes to an imported world where the export holds the records and the log its world held, and fails where either was edited.

## 3. A calendar lies at one place in every history, or its start is a member of them

Of the [Note on parts](../SPEC.md#notes): calendars that start at a fixed instant are read by every record without joining any two.

Let `F` be the least set of calendars that holds the reference calendar and each calendar whose `start` is a date without `era` of a calendar of `F`. These are the **fixed** calendars.

**Claim.** A date without `era` of a fixed calendar names the same granules in every history. Any other calendar `c` starts at a point `o(c)` that a history places, and a value of `c` reads no member but `o(c)` and, for a date with `era`, the start of that era.

**Proof.** The length of a granule reads no start. A granule of the reference calendar's last unit is 1 long, and one of another calendar's last unit is `count` granules of a unit of its `base` whose granules have one length. `base` forms no cycle, so each length is a number the records give. Every other granule is as long as its children together ([AKASHA-3](../../AKASHA-3/SPEC.md#instants-and-granules)).

So the granules of a calendar are known once the instant its first granule begins at is. For the reference calendar it is instant 0. For another calendar of `F` it is the start of a granule that a date without `era` of an earlier calendar of `F` names, which by induction on the steps that build `F` is one instant in every history. The `start` of a calendar outside `F` is an anchor, a time, a date with `era` or a date of a calendar outside `F`, so its instant is a point the history places, `o(c)`. A date with `era` is counted from the era's start, a point placed by a time ([AKASHA-3](../../AKASHA-3/SPEC.md#the-calendar-record)). ∎

`o(c)` may not be read as known. Let days and sols be counted from 1 and each be 1 long, and let the calendar of sols start at a landing that no record dates. A storm is placed on sol 1 and on day 11, so `9 < o(c) < 11`. A harvest is placed on sol 5, so it lies between 13 and 16. When the storm moves to day 21 the harvest moves with it, though no record of the one names the other. What joins them is that both read `o(c)`.

## 4. The histories are a product over the parts

Of the [Note on parts](../SPEC.md#notes): the histories of one part combine with those of every other freely.

Let `K` be the branches and the fixed calendars. A record `r` outside `K` **reads** the members its conditions read and the members a claim or another field of it names. By the rules these are:

| what the record holds | what it reads |
|---|---|
| an id of an event, a calendar or a recurrence | the points of that record, and what the record says |
| an id of an entity | the stages of the entity, its personal time, the stage a reference to it means, its positions and stays, its knowing and believing and the first values of its fluents, and so what every record that names the entity says of them |
| an event selector | the points and places of every event it may pick ([AKASHA-5](../../AKASHA-5/SPEC.md#effects)) |
| a `text` without `truth` | the value of its string ([AKASHA-2](../../AKASHA-2/SPEC.md#truth)) |
| a date, a span or a part list of a calendar outside `K`, or a date with `era` | the start of that calendar, or of that era (3) |
| a place that a `location` effect moves, or whose `within` names a place that may not exist | the stays and positions of every place, and every route ([AKASHA-11](../../AKASHA-11/SPEC.md#whereabouts-in-one-history)) |
| a `knows` or `believes` without `entity` in a statement, or in what a `learns` effect or a `uses` entry asserts | what it reads of each entity, for every entity ([AKASHA-2](../../AKASHA-2/SPEC.md#propositions)) |

A `knows` or `believes` without `entity` in a claim is a condition of no history. It joins nothing, and the entry of the claim ranges over every part (5). Two records are **joined** where one member is read by both. A **part** `P` is a class of the records outside `K` under the chains of joined records. `X(P)` is the members the records of `P` read, and `H(P)` the values of `X(P)` that meet every condition a record of `P` makes. A member no record reads is **free**.

**Claim.** Seen on the members the records read, `H` is the product of the `H(P)` over all parts. Each history so seen has values for the free members.

**Proof.** Let `P` and `Q` be two parts. If a member were in `X(P)` and in `X(Q)`, a record of each would read it, and `P` and `Q` would be one part. So the `X(P)` are disjoint. A condition has all its makers in one part, as each of them reads what it reads. What it asks of them is given by the records of that part and by `K`. So a condition reads the members of one `X(P)`, and besides them only `K`, which is the same in every history (3). A choice of values for all the `X(P)` therefore meets every condition exactly where its values on each `X(P)` meet those of `P`. That is the product.

A free member is held by the rule of [AKASHA-2](../../AKASHA-2/SPEC.md#truth) that gives it, and such a rule may read members of more than one part: an entity comes to know an event no earlier than the event starts. But each rule leaves its member a value whatever the others are. An entity came to know or believe nothing through no recorded way. It was somewhere no record names. A fluent did not hold before its first change. An entity no entry lists took no part. A reference means one of the stages that hold the instant, or, where none does, one of those it may read out of world time, and there is always one. An origin, a length lived, a course inside a lived stretch and the length of a lapse each have a range that is not empty. A `text` is `true` or `false`. So values can be given to the free members one after another, whatever the parts hold. ∎

The histories split as the independent subproblems of a constraint satisfaction problem do. The components of the points ([AKASHA-8](../../AKASHA-8/SPEC.md#notes)) are the same split one level down.

## 5. An entry a batch changes reads a part the batch reaches

Of the [Note on parts](../SPEC.md#notes): a batch changes only the entries that read a part holding a record it puts or deletes.

Let the batch put and delete no calendar and no branch, and let `W` and `W'` each allow a history. A record the batch puts or deletes is **touched**. An entry of `age`, `fluent`, `truth` or `open` reads a set of parts: that of the event, claim, statement or question it is of, that of a `public` event it asks the knowing of, and every part where it ranges over every entity.

**Claim.** If no part the entry reads holds a touched record, neither in `W` nor in `W'`, the entry has one value in both worlds, and no impact lists it.

**Proof.** First, the parts are the same ones. Let `r` be an untouched record, `P` its part in `W` and `P'` its part in `W'`, neither with a touched record. Every record of `P` is then in `W'` unchanged. What joined two of them in `W` joins them in `W'`, so `P` is a subset of `P'`. In the same way `P'` is a subset of `P`. So `P = P'`, with the same records and the same `K`, and so the same conditions, and `H(P)` is the same set in both worlds.

Second, the entry reads no more than that. In one history its value, or the value of the proposition it is the truth of, is a function of the members of the parts it reads and of free members whose rules read those parts alone. By 4 the values these take over `H` are those they take over the product of the `H(P)` of the parts read, since every other factor holds at least one choice and no choice there bears on them. A truth is `true`, `false` or `open` by that set of values ([AKASHA-2](../../AKASHA-2/SPEC.md#truth)), ages are its least and its most, and an open question asks that something hold in every history or in some. So each is the same in both worlds. ∎

The same proof gives that the range of a point changes only where its part holds a touched record, and that the order of two events changes only where the part of either does.

An entry that reads every part may be changed by any batch. That both worlds allow a history is needed: a factor with no choice empties the product, and over no history every proposition is `true` and `false` at once. So where no history of one of the worlds is found, an entry of any part may be given as `undecided` on that side.

## What it rests on

- [AKASHA-1](../SPEC.md): what a batch does ([Batches](../SPEC.md#batches)), what dropping a record removes ([Validation](../SPEC.md#validation)), what an impact lists ([Acceptance](../SPEC.md#acceptance)).
- [AKASHA-2](../../AKASHA-2/SPEC.md#truth): what a history fixes, and truth across histories.
- [AKASHA-3](../../AKASHA-3/SPEC.md#other-calendars): what a calendar's `base` and `start` give, and granules.
- [AKASHA-4](../../AKASHA-4/SPEC.md#ways-of-knowing), [AKASHA-5](../../AKASHA-5/SPEC.md#effects), [AKASHA-8](../../AKASHA-8/SPEC.md#references-to-an-entity), [AKASHA-11](../../AKASHA-11/SPEC.md#whereabouts-in-one-history): what a record reads of the records it names.
- [AKASHA-7](../../AKASHA-7/SPEC.md#export-and-import): what an import keeps.

## Not proven

- That the minimal conflicting set is the smallest one, or the only one. A world may hold several, and the order of the ids picks one.
- That the set is minimal where a step is left undecided. A record is dropped only where the rest is found to allow no history, so what is left is conflicting, but it may hold a record it does not need.
- That the table of 4 is whole. It is a reading of the rules of each form, and a form added to them needs its row.
- That an entry of a reached part changes. A batch may touch a part and leave every entry as it was.
- That an impact shows every change of a history. Two events may change their order while no range of either changes, and `order` lists only pairs with an event in `moved` or added ([Acceptance](../SPEC.md#acceptance)).
