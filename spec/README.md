# The Akasha specification

This is where what is decided about Akasha is kept. Whatever is built or done for Akasha follows it, and nothing that work does adds to it. Where a decision lands a cost on the work, or where it cannot be measured, the spec that makes the decision says so in a **Note.**, so whoever does the work next is told rather than left to find it.

**This describes Akasha before its first release.**

## What Akasha is

Akasha is the archive of one fictional world. Its **author**, whoever decides what the world's history is, builds it up over time: its calendar, its people and places, what happened, and what each of them knew, believed and said. Akasha keeps it as one history that never contradicts itself, or, where the world's history runs more than one course, as one such history per **branch**, every branch on the one clock of the world. Anything made from the world, a **work**, shows some of that history, and the archive does not depend on what the works are.

- **One store is one world.** Every work set in the world reads the same store.
- **The archive grows by being filled in.** What the author has not decided yet is kept as an open question, and an event can be placed only as closely as the author has said. Filling one in later is checked against everything already there.
- **The canon is the history, not a work.** Works are not stored. A work shows part of the history in its own order, often through someone's eyes, and what its audience has been shown by a given point is the work's to track.
- **The canon is written from the omniscient view.** Facts are so. What a character believes or says is recorded as theirs, and its truth is computed against the facts.
- **The order the canon is written in is its own.** It is unrelated to world time and to the order of any work. What no work has revealed yet, and may never reveal, is canon like the rest.
- **World time is counted on the world's own calendar,** which the world defines as data once it says a date or a span ([AKASHA-3](AKASHA-3/SPEC.md)).
- **Akasha holds no language model.** Turning prose or the author's intent into records is the work of whoever writes to it, usually an LLM session. Akasha validates, computes and answers without one, the same way every time.
- **Akasha does the arithmetic.** Dates, ages, elapsed time, travel, who knows what and when, and the truth of every claim follow from the records. Whoever writes the records states what was said and computes nothing.
- **Akasha does not choose the history.** Where the history is undecided it keeps the question open. Where a change conflicts it says what conflicts and where things could still fit, and the choice stays with the author.
- **Only what is surely contradictory is refused.** What is unknown or undecided is accepted and answered as open.
- **A change shows what it moves.** Before and after any change the author can see every date, truth and choice it shifts, not only whether it was accepted.

## The world model

Akasha does not simulate a world. It holds the concepts a world told in text stands on, the world's spacetime and what the beings in it are and hold, and computes from them what the records imply.

- **Time** is the ground. The world has one clock, counted on its own calendars, with their eras, parts and recurrences, and every record lies somewhere on it. Where the history runs more than one course, time branches, and each branch is one course on that clock.
- **Space** is the world's places, each within the places that contain it. A place is where it was put until a record moves it, and what is in it goes with it.
- **Events** are what happens: each lies over a stretch of time at a place, with those who take part in it present there.
- **Change** is what starts and stops holding in time. A fluent holds from a start until a stop, and nothing changes without a record of it.
- **Existence.** An entity is in the world over its stages. Outside them it is out of world time: at no place, in no event and of no age, while what it knows, believes and holds goes on in its own order.
- **A stage is a worldline.** At each instant it holds, it is at one place, and it has a clock of its own, its personal time. The stages of one entity form a graph: one may split into several, and several may merge into one.
- **Causal structure.** How soon anything can get from one place to another, by any means or by a named one, is what the routes say, and an entity comes to know only along a way: taking part, being told, finding out, and not before what it comes to know. A record whose `way` explains how is held to neither: a move is free of the routes, and a learning of the order of events.
- **Knowing, believing and saying.** What an entity knows is true. What it believes or says may not be, and its truth is computed against the facts. What it does may rest on what it knows.
- **Truth.** The records allow one or more histories, each a course the world may have taken, and a proposition is true where it holds in every one ([AKASHA-2](AKASHA-2/SPEC.md)).

The world's dynamics, what follows from what, are not held. Everything else an author records, a mood, an alliance, a title, is a fluent of the author's own keys, which Akasha follows in time without knowing what it means.

A rule Akasha applies is one of three kinds:

- **A definition** says what a concept is, and holds in every world: what is known is true, knowing an event is knowing who took part in it, a stage is at one place at an instant, an entity out of world time is at no place.
- **A default** says how a world goes where the records say nothing, and holds until a record says otherwise: personal time runs with world time unless `lived` says how much was lived, one who takes part in an event knows it unless the entry says `"knows": false`, an event's participants are those it lists unless it has `others`, one comes to know what happens no earlier than it happens unless a `learns` says by what `way`, and a state holds until a change stops it unless its effect says how long it `lasts`.
- **A law of the world** holds only where the author records it: the least time between two places is a route, in the branches it holds in, and a move whose `way` explains it is not held to the routes.

A concept enters the world model only where its rules close over the records, and hold whatever the world is like. A world that breaks a default or has no such law needs nothing from Akasha but its records.

## How the specification works

The specification is a record of decisions, kept as specs. A spec is not rewritten once it is decided. When what it decides has to change, a new spec replaces it, and the old one stays where it was: what held before is still there to read, it is plain that it no longer holds, and the spec that replaced it says what holds instead. So the specification is also the project's history, and it can be read in the order things were decided.

A spec belongs to a series. A series is a folder that holds a `TEMPLATE.md`, and the template gives the series' prefix, the fields a spec's head may write and the sections every spec holds. `spec/` is a series itself when it holds a template, and each folder in it that holds one is a series too. Beside its series, `spec/` holds this page and the review in [`review/`](review/README.md), and nothing else.

A spec is a folder `<PREFIX>-N/` in its series: its `SPEC.md`, and beside it, in folders, the resources only that spec needs, such as the cases that measure it. What the project uses everywhere, its tools and its code, is not a spec's to hold. `<PREFIX>-N` is the spec's key and names it across the specification. N is the next number free in the series when the spec is drafted, it is never used again, and it says nothing else about the spec.

A `SPEC.md` opens with `# <PREFIX>-N:` and its title, then the fields its template declares, in the template's order. Status is always written:

- **`draft`**: proposed, not decided. It is changed freely and nothing is held to it. A draft that is not accepted is deleted.
- **`accepted`**: decided. A draft is accepted when it meets [the acceptance criteria](review/CRITERIA.md), which a review checks one by one.

Every `SPEC.md` holds every section of its template, in order, and a section with nothing to say is left empty.

**How a rule is written.** A rule gives a form whole, the way a drawing gives a part's dimensions and not only its material. What a name, a spelling, a field or a layout may be is a grammar or a table, and the prose beside it says what each part means. A rule says what a thing is. It is not written against the one input that raised it: that input is a case, and why the form is what it is goes in a **Note.**

**What a sentence claims.** A spec is read by whoever will hold work to it, so each sentence shows what it is: something the work must do, the reason for it, or what the reason rests on. What Akasha decided is stated as certain, because deciding made it so. What Akasha learned and did not decide, by measuring, by observing something it does not control, by being told, is stated with the certainty it has and no more, with enough of where it came from that a reader can judge how far it reaches. Nothing that was only observed stands where a requirement belongs. A number in a requirement is one the work meets on every machine, so what the machine decides, how long a thing takes or how much memory it holds, is not written as one: a requirement on cost says how the cost grows, a reason that rests on cost gives it against another way's, as a ratio, and what was read off one machine is kept outside the spec.

**Supplement or supersede.** An accepted spec is supplemented in place while what it decides stays as it was: its prose made clearer, its resources added to or corrected. Where it has cases, that means every case keeps its answer. A change to what it decides is not a supplement. It is a new spec that replaces the old one whole and says so on the line after its status, `Supersedes: <KEY>, <KEY>`, naming specs of any series. Nothing replaces part of a spec. A spec is superseded when an accepted spec names it under `Supersedes`, and when that spec is accepted, the superseded one says so on its own head, `Superseded-By: <KEY>`, so whoever opens it sees at once that it no longer holds. Its text is not touched. The two always agree: a spec writes `Superseded-By` exactly when accepted specs name it under `Supersedes`, and names each of them once. Until Akasha's first release, an accepted spec is changed in place even when what it decides moves.

**Release.** When Akasha is released, each spec accepted since the release before says on its head which release it entered, `Release: <release>`, so whoever opens it sees when its rules began to hold. The line is written when the release is cut, and a draft has none. The repository's tags stay the record of what each release held, and a spec stopped holding at the `Release` of the spec that superseded it.

A draft makes the changes it needs in accepted specs beside it, before it is reviewed: a supplement in place, and a spec whose decision moves named under its `Supersedes`. The review reads the draft with those changes.

Akasha as it stands is every accepted spec that no accepted spec supersedes, the live set. Which specs those are is worked out from the heads and never written down. The specification is kept the way spec-series keeps one, and its tools check and write what this page decides without judgement.

Read [AKASHA-1](AKASHA-1/SPEC.md) first for how a world changes, then [AKASHA-3](AKASHA-3/SPEC.md) for its calendar, [AKASHA-8](AKASHA-8/SPEC.md) for where events lie in world time, then [AKASHA-2](AKASHA-2/SPEC.md) for what is true in it, [AKASHA-4](AKASHA-4/SPEC.md) for who knows what, [AKASHA-11](AKASHA-11/SPEC.md) for who is where, [AKASHA-5](AKASHA-5/SPEC.md) for the entities and events themselves and the facts that hold for a while, [AKASHA-6](AKASHA-6/SPEC.md) for the questions a world answers, [AKASHA-9](AKASHA-9/SPEC.md) for a world whose history runs more than one course, [AKASHA-7](AKASHA-7/SPEC.md) for where a world is kept, and [AKASHA-10](AKASHA-10/SPEC.md) for the command line that reaches it.

## Conformance

A spec may be measured. Where its rules can be checked, its cases hold them, and whether the work conforms is a fact a run prints and never a judgement. Where they cannot be checked, the review judges the spec by its text alone.

**must / must not** are requirements. **refuses** means the implementation raises an error naming what was wrong and produces nothing else: no partial result, no best guess.

**Note.** A paragraph opening with **Note.** is not a requirement. It says what a rule is for, what an implementation is likely to get wrong, or what the rule would cost written another way. It may give the evidence a rule rests on, with the conditions it was gathered under. Removing every one of them removes nothing the work is held to, and no case measures one.

The cases are the rules written as data. A case has a name, a note saying which rule it measures and how, an input, and what is expected of it: an answer, or a refusal at a stage. One case breaks one rule, and its note says which. A runner reads each case, gives its input to the implementation, and compares what comes back with what is expected. An implementation that pins a version of this specification conforms to it when it passes the cases of every live spec at that version.

The AKASHA series is measured. The format of a case, the folder that holds the cases and the runner are decided by the spec that introduces the first runner. Until then each spec is judged by its text. A batch refuses at one of four stages, named `shape`, `reference`, `time` and `checks` ([AKASHA-1](AKASHA-1/SPEC.md)), and a case that expects a refusal names the stage.
