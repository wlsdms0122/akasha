# The Akasha specification

This is where what is decided about Akasha is kept. Whatever is built or done for Akasha follows it, and nothing that work does adds to it. Where a decision lands a cost on the work, or where it cannot be measured, the spec that makes the decision says so in a **Note.**, so whoever does the work next is told rather than left to find it.

**This describes Akasha before its first release.**

## What Akasha is

Akasha is the archive of one fictional world. Its **author**, whoever decides what the world's history is, builds it up over time: its calendar, its people and places, what happened, and what each of them knew, believed and said. Akasha keeps it as one history that never contradicts itself, or, where the world's history runs more than one course, as one such history per **branch**, every branch on the one clock of the world. Anything made from the world, a **work**, shows some of that history, and the archive does not depend on what the works are.

- **One store is one world.** Every work set in the world reads the same store.
- **The archive grows by being filled in.** What the author has not decided yet is kept as an open question, and an event can be placed only as closely as the author has said. Filling one in later is checked against everything already there.
- **The canon is the history, not a work.** Works are not stored. A work shows part of the history in its own order, often through someone's eyes, and what its audience has been shown by a given point is the work's to track.
- **The canon is written from the omniscient view.** Facts are so. What an entity believes or says is recorded as its own, and its truth is computed against the facts.
- **The order the canon is written in is its own.** It is unrelated to world time and to the order of any work. What no work has revealed yet, and may never reveal, is canon like the rest.
- **World time is counted on the world's own calendar,** which the world defines as data once it says a date or a span ([AKASHA-3](AKASHA-3/SPEC.md)).
- **Akasha holds no language model.** Turning prose or the author's intent into records is the work of whoever writes to it, usually an LLM session. Akasha validates, computes and answers without one, the same way every time.
- **Akasha does the arithmetic.** Dates, ages, elapsed time, travel, who knows what and when, and the truth of every claim follow from the records. Whoever writes the records states what was said and computes nothing. A line no proposition can say is kept as text, and its truth is the author's word or open.
- **Akasha does not choose the history.** Where the history is undecided it keeps the question open. Where a change conflicts it says what conflicts and where things could still fit, and the choice stays with the author.
- **Only what is surely contradictory is refused.** What is unknown or undecided is accepted and answered as open.
- **A change shows what it moves.** Before and after any change the author can see every date, truth and choice it shifts, not only whether it was accepted.

## The world model

Akasha does not simulate a world. It holds the concepts a world told in text stands on, the world's spacetime and what the beings in it are and hold, and computes from them what the records imply.

- **Time** is the ground. The world has one clock, counted on its own calendars, with their eras, parts and recurrences, and every record lies somewhere on it. Where the history runs more than one course, time branches, and each branch is one course on that clock.
- **Space** is the world's places, each within the places that contain it. A place is where it was put until a record moves it or the place it is in ends, and what is in it goes with it.
- **Events** are what happens: each lies over a stretch of time at a place, with those who take part in it present there.
- **Change** is what starts and stops holding in time. A fluent holds from a start until a stop, and nothing changes without a record of it.
- **Existence.** An entity is in the world over its stages. Outside them it is out of world time: at no place, in no event and of no age, while what it knows, believes and holds goes on in its own order.
- **A stage is a worldline.** At each instant it holds, it is at one place, and it has a clock of its own, its personal time. The stages of one entity form a graph: one may split into several, and several may merge into one.
- **Causal structure.** How soon anything can get from one place to another, by any means or by a named one, is what the routes say, and an entity comes to know only along a way: taking part, being told, finding out, and not before what it comes to know. A record whose `way` explains how is held to neither: a move is free of the routes, and a learning of the order of events.
- **Knowing, believing and saying.** What an entity knows is true. What it believes or says may not be, and its truth is computed against the facts. What it does may rest on what it knows.
- **Truth.** The records allow one or more histories, each a course the world may have taken, and a proposition is true where it holds in every one ([AKASHA-2](AKASHA-2/SPEC.md)).

The world's dynamics, what follows from what, are not held. Everything else an author records, a mood, an alliance, a title, is a fluent of the author's own keys, which Akasha follows in time without knowing what it means.

A rule Akasha applies is one of three kinds:

- **A definition** says what a concept is, and holds in every world: what is known is true, knowing an event is knowing who took part in it, a stage is at one place at an instant, an entity out of world time is at no place, one who has merged has lived no less than any of the stages that merged.
- **A default** says how a world goes where the records say nothing, and holds until a record says otherwise: personal time runs with world time, and goes on from the greatest at a merge, unless `lived` says how much was lived, an entity is in the world always, in every branch, unless an `exists` effect says when it started or ended and in which branches, what happens in another branch alone is not known in this one unless a `learns` says it is, one who takes part in an event knows it unless the entry says `"knows": false`, an event's participants are those it lists unless it has `others`, one comes to know what happens no earlier than it happens unless a `learns` says by what `way`, and a state holds until a change stops it unless its effect says how long it `lasts`.
- **A law of the world** holds only where the author records it: the least time between two places is a route, in the branches it holds in, and a move whose `way` explains it is not held to the routes.

A concept enters the world model only where its rules close over the records, and hold whatever the world is like. A world that breaks a default or has no such law needs nothing from Akasha but its records.

## Foundations

The world model rests on concepts that philosophy, physics and mathematics already name. Each is listed here by its standard name, with what Akasha takes from it, what it leaves out, and the spec that decides it. The list decides nothing: the rules are the deciding spec's, and where a rule rests on an argument, the argument is in that spec's Notes.

- **Absolute time, dense and granular** ([AKASHA-3](AKASHA-3/SPEC.md), [AKASHA-9](AKASHA-9/SPEC.md)). The world has one clock, its instants the real numbers, the same for every place and every branch, as Newton's absolute time is. The relativity of simultaneity is left out. A calendar is a system of time granularities over that clock, and a date names a granule, a half-open stretch, not an instant.
- **Allen's interval algebra** ([AKASHA-8](AKASHA-8/SPEC.md)). An event lies over an interval between two points. An event whose `time` places both its points and that is placed `after` or `before` another stands to it in Allen's *after* or *before*, and `precedes` is his *before* or *meets*. An event may last no time, which Allen's intervals may not, so relations are written over the points, not as interval primitives.
- **Simple temporal networks and disjunctive temporal problems** ([AKASHA-8](AKASHA-8/SPEC.md)). The points and the bounds between them form a simple temporal network with granularities, solved over difference bounds that carry whether they are strict. Records that may lie in more than one region make it a disjunctive temporal problem. Personal time makes it a linear program, and with those disjunctions a disjunctive linear one. The Notes say what each costs and where the solving is exact.
- **Independent subproblems** ([AKASHA-8](AKASHA-8/SPEC.md), [AKASHA-1](AKASHA-1/SPEC.md)). With instant 0 fixed, the points fall into components, and the set of histories is the product of the components' sets, so a search costs the sum of its components, not their product. The records fall into parts the same way, and a change moves only the answers that read its parts, unless it touches a calendar, a branch or what they name, or a history of either world is not found. Each spec's Notes give the argument.
- **Branching time** ([AKASHA-9](AKASHA-9/SPEC.md)). A world may run more than one course, each a branch, all on the one clock. Branching time's tree is left out: there is no branch point, a record without `branches` holds in every branch, and nothing keeps the shared past shared.
- **Containment** ([AKASHA-11](AKASHA-11/SPEC.md)). At each instant the places form a partial order: a place contains itself, the places in it and so on down, and no place lies inside a place it contains. A place carries what is in it when an event moves it.
- **The event calculus** ([AKASHA-5](AKASHA-5/SPEC.md)). An attribute or a relation is a fluent that an event's effect starts or stops, and before its first change it holds as the history gives it, the calculus's *Initially*. Nothing changes without a record: the commonsense law of inertia, the calculus's answer to the frame problem, with `lasts` as a stop where no other change comes. What follows from what, the world's causal laws, is left out, and so are the ramifications they would carry.
- **Temporal parts and personal time** ([AKASHA-8](AKASHA-8/SPEC.md)). An entity persists through stages, temporal parts in Lewis's sense, and each stage has a personal time, Lewis's term from his account of time travel, which plays the part a worldline's proper time plays in physics. Dilation by speed or gravity is left out: personal time runs with world time unless a `lived` says how much was lived.
- **Worldlines, fission and fusion** ([AKASHA-8](AKASHA-8/SPEC.md)). A stage is at one place at each instant, so it traces a worldline, and a being in two places at once is two stages. One stage may split into several, a fission as the debates on personal identity call it, and several may merge into one, a fusion. Knowing runs along a stage's line, so after a split neither side knows what only the other learned until they merge.
- **Causal structure** ([AKASHA-11](AKASHA-11/SPEC.md), [AKASHA-4](AKASHA-4/SPEC.md)). As nothing in relativity reaches a place sooner than light could, no one in Akasha gets between places sooner than a route allows, and nobody comes to know an event before it happens. The bound is not a speed: it is the least `travel` of the recorded routes that lead on the trip, a law of the world the author writes. News is held to no route, and a record whose `way` explains otherwise is held to neither bound.
- **Knowledge and belief** ([AKASHA-4](AKASHA-4/SPEC.md), [AKASHA-2](AKASHA-2/SPEC.md)). Knowing is factive, the T axiom of epistemic logic: what is known is true, and a `learns` of a proposition asserts it. Believing and saying are not factive, and their truth is computed against the facts. Knowing is a fluent of the knower, read in their personal order.
- **Possible worlds and supervaluation** ([AKASHA-2](AKASHA-2/SPEC.md)). Each history is one possible world, a model of the records that fixes everything they leave open. A proposition is `true` or `false` where it is so in every history and `open` otherwise, the indeterminate value of supervaluation. There is no modal operator and no accessibility between worlds: what may be is what is not `false`.
- **The open world** ([AKASHA-2](AKASHA-2/SPEC.md), [AKASHA-4](AKASHA-4/SPEC.md)). A missing record is no evidence. What is not recorded is open, not false: before any recorded way, whether one knows is `open`, as a history may give a way no record names, and no question answers a superlative such as the youngest, as a record not yet written may beat it ([AKASHA-6](AKASHA-6/SPEC.md)). The closed world, negation as failure, is left out but for three defaults, each of which a record changes. A fluent changes only where a record changes it, the inertia of the event calculus, so knowing a record stops stays stopped until a record starts it again. An entity's stages are those the records give ([AKASHA-8](AKASHA-8/SPEC.md)). An event that holds in another branch alone is not known in this one without a recorded way, though whether one knows that it happened there, a proposition with `in`, is open like any other ([AKASHA-9](AKASHA-9/SPEC.md)).
- **Minimal unsatisfiable subsets** ([AKASHA-1](AKASHA-1/SPEC.md)). A batch refused at the time phase names a minimal conflicting set of records, an MUS taken by record and found by a deletion filter, and `undecided` is a solver's `unknown`.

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

The cases are the rules written as data. A case has a name, a note saying which rule it measures and how, an input, and what is expected of it: an answer, or a refusal at a phase. One case breaks one rule, and its note says which. A runner reads each case, gives its input to the implementation, and compares what comes back with what is expected. An implementation that pins a version of this specification conforms to it when it passes the cases of every live spec at that version.

The AKASHA series is measured. The format of a case, the folder that holds the cases and the runner are decided by the spec that introduces the first runner. Until then each spec is judged by its text. A batch refuses at one of four phases, named `shape`, `reference`, `time` and `checks` ([AKASHA-1](AKASHA-1/SPEC.md)), and a case that expects a refusal names the phase.
