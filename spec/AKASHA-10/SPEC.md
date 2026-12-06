# AKASHA-10: The command line

Status: draft

## Summary

Whoever works with a world, an author or an LLM session, does so through one command line, `akasha`, whose commands are the batch of [AKASHA-1](../AKASHA-1/SPEC.md), the questions of [AKASHA-6](../AKASHA-6/SPEC.md), the making, export and import of the world [AKASHA-7](../AKASHA-7/SPEC.md) keeps, and a help for the reader. Every command but `help` reads its input as JSON and writes its answer as JSON, so a program can act on it without parsing prose.

## Motivation

A world is kept in one store ([AKASHA-7](../AKASHA-7/SPEC.md)), and the specs before it say what a world holds and answers. What reaches them is a separate matter: the forms of the command line, what each command reads and writes, and how it ends. The store changes when what a world holds changes, and every implementation must read a world another wrote. The command line changes when the way a world is worked with changes, as when a help was added for a reader who had never seen Akasha. Each command here is one line, its arguments, its input and its output; what it means is the spec its output row names.

## Rules

### Commands

| command | input | output |
|---|---|---|
| `akasha init <world>` | none | `{}`, after making an empty world: the bundle, `world.db`, its tables, `akasha` holding the implementation's version, and `records` and `log` empty |
| `akasha apply <world>` | a batch on standard input | the impact, or the refusal ([AKASHA-1](../AKASHA-1/SPEC.md)) |
| `akasha apply <world> --dry-run` | a batch on standard input | the same, leaving the world as it was |
| `akasha ask <world> <question>` | the question's input as JSON on standard input | the answer, or the refusal ([AKASHA-6](../AKASHA-6/SPEC.md)) |
| `akasha ask <world> <question> --with <batch file>` | the same | the answer, or the refusal, asked of the copy the batch in the file leaves ([AKASHA-6](../AKASHA-6/SPEC.md)) |
| `akasha export <world> <folder>` | none | `{}`, after writing the export of the world into the folder, which it makes; or the refusal ([AKASHA-1](../AKASHA-1/SPEC.md)) |
| `akasha import <folder> <world>` | none | `{}`, after making the world from the export in the folder; or the refusal ([AKASHA-1](../AKASHA-1/SPEC.md)) |
| `akasha help`, `akasha --help` | none | text: each command with its arguments, input and output in a line, the names of the questions, the default search limit and the exit statuses |
| `akasha help <command>`, `akasha <command> ... --help` | none | text: the command's arguments, input and output, and for `ask` each question with the form of its input ([AKASHA-6](../AKASHA-6/SPEC.md)) |

`apply`, `ask` and `import` also take `--search <n>`, the search limit (Search limit). A command's options, `--dry-run`, `--with <batch file>` and `--search <n>` where it takes them, follow its other arguments in any order, each at most once.

A command line whose first argument names a command and any later argument is `--help` is that command's help, whatever its other arguments. `help` writes text, for the caller and in English, and exits 0; its wording is the implementation's. Every other command writes one JSON value to standard output, of the form the spec its output row names gives, and exits 0 when it answers, the batch is accepted or what it makes is made, and 1 when it refuses. It exits 2, writes nothing to standard output and writes one line to standard error saying which of these it met, when:

- its command-line arguments are not of the forms above;
- the `<world>` of `init` or `import`, or the `<folder>` of `export`, already exists;
- the `<world>` of another command is not a folder, or the `<folder>` of `import` is not a folder;
- a file it must read cannot be opened, or a file or folder it must make cannot be made.

A command that exits 2 leaves nothing it began to make. Standard input or a `--with` file that is not JSON ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) is input not of its form: a batch refuses at the shape phase with one reason, `field` `""`, `problem` `"form"` and every other field `null`, and a question as [AKASHA-6](../AKASHA-6/SPEC.md) gives.

### Search limit

Deciding a truth, or whether the records allow a history, can take work that grows exponentially with the time constraints that have more than one way to hold, so each search an implementation makes for a history stops after a bounded amount of work ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). The **search limit** is that bound, the same for every search one command makes. With `--search <n>` it is `<n>`, a positive integer of at most 2^53 - 1 written in decimal digits without a leading zero, counted in the steps of the implementation's search; without it, it is the implementation's default, which `help` gives. A `<n>` of any other form is a command line not of the forms above.

Every other bound an implementation puts on its work grows with the search limit too, so that one limit governs all the work a command does: such as the alternatives it reads a time constraint into, the readings of an entity's stages it compares, the solutions it reads ranges from, or the rounds it tightens a network for. Each is the same under the default as without the option, and none is lower under a larger limit. A bound on what the input may be, such as how deep JSON nests or how large a number is, is not a bound on work and does not grow.

The search limit changes how much is decided, never what is decided. A search under a larger limit goes at least as far as one under a smaller:

- a truth `"true"`, `"false"` or `"open"` under one limit is the same under every larger one, and a truth `"undecided"` may be decided under a larger one, as may the instants a `fit` holds as undecided and the grounds of an item that holds none as its search is bounded ([AKASHA-6](../AKASHA-6/SPEC.md));
- the time phase refuses only where it has found that the records allow no history ([AKASHA-2](../AKASHA-2/SPEC.md#truth)), so a larger limit may refuse a batch that a smaller one accepts, and never accepts one that a smaller one refuses;
- an output that is not cut (below) is the same under every larger limit.

An output of `apply`, `ask` or `import` is **cut** where some of the work that made it stopped at a bound: a search for a history, or any reading or search behind the output, that stopped before it was done. A cut output holds `"cut": true` as a member of its top-level object, beside the members its form gives; an output that is not cut does not hold `cut`. In a cut output:

- a truth `"undecided"` may be one a larger limit decides, where in an output that is not cut it is one the implementation leaves undecided under any limit;
- a range, length or age ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)) is an outer bound: every history the records allow lies within it, and it may be wider than the exact one, and so may the entries an impact lists as moved ([AKASHA-1](../AKASHA-1/SPEC.md#acceptance));
- a list read from where points may lie, such as the `by` of a refusal's `fluents` ([AKASHA-1](../AKASHA-1/SPEC.md#refusals)), may hold more than the exact one;
- an acceptance may be one a larger limit refuses.

The impact of a batch compares the world before and the world after, each read under the command's search limit ([AKASHA-1](../AKASHA-1/SPEC.md#acceptance)), so a truth it lists as changed was changed by the batch and not by the limit. `ask` holds the stored world to the phases up to the time phase again, under its own search limit ([AKASHA-7](../AKASHA-7/SPEC.md#reading-and-changing-the-world)), so a world accepted under one limit may be refused under a larger one that finds its records allow no history.

## Interactions

The store each command reads and writes, the transaction it works in and the text forms of its output are [AKASHA-7](../AKASHA-7/SPEC.md). The batch, its phases, the refusal and the impact are [AKASHA-1](../AKASHA-1/SPEC.md). The questions are [AKASHA-6](../AKASHA-6/SPEC.md).

## Alternatives considered

**One option for each bound of the implementation.** An implementation bounds its work in several places, and their names and number are its own. The reader, usually an LLM session, wants one thing of them: to answer quickly, or to decide more where an answer is undecided. One limit that every bound grows with says that, whatever the implementation.

**A mark on each item a bound cut.** A truth or a range could say itself that a bound cut it. The reader's choice is the same either way, to raise the limit or to ask narrower, and the parts of one output share the searches behind them, so a bound that stops one reading may loosen several items at once. One member on the output says what the reader acts on, and leaves every answer that is not cut as it is.

**Growing each bound in proportion to the limit.** A bound on a number of routes each of which doubles the ways read grows so that the ways grow in proportion instead, as its work does; grown in proportion itself, a large limit would let it read more ways than any machine can.

**A limit in seconds.** It fits how a reader waits, but the same question would be answered differently on a busy machine and an idle one, and two runs could not be compared. A count of steps gives the same answer for the same limit on every machine.

**Prose output for people.** The usual reader of a command's output is a program, an LLM session that records and checks. A person reads JSON through a viewer, and prose for people can be made from the JSON; the other way round needs a parser for prose. `help` is the one command written for a reader, since it is read before anything is asked.

## Notes

**Note.** A caller that gets a truth `"undecided"`, or an output that is cut, can go further two ways: ask again with a larger `--search`, or ask `truth` with `subset` naming the records that bear on it, such as the events `timeline` gives for a person, a place or a period ([AKASHA-6](../AKASHA-6/SPEC.md#items)). A small limit answers quickly, and what it decides stays decided under a larger one.

