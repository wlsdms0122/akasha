# AKASHA-10: The command line

Status: draft

## Summary

Whoever works with a world, an author or an LLM session, does so through one command line, `akasha`, whose commands are the batch of [AKASHA-1](../AKASHA-1/SPEC.md), the questions of [AKASHA-6](../AKASHA-6/SPEC.md), the making, export and import of the world [AKASHA-7](../AKASHA-7/SPEC.md) keeps, and a help for the reader. Every command but `help` reads what input it takes as JSON and writes its answer as JSON, so a program can act on it without parsing prose.

## Motivation

A world is kept in one store ([AKASHA-7](../AKASHA-7/SPEC.md)), and the specs before it say what a world holds and answers. What reaches them is a separate matter: the forms of the command line, what each command reads and writes, and how it ends. The store changes when what a world holds changes, and every implementation must read a world another wrote. The command line changes when the way a world is worked with changes, as when a help was added for a reader who had never seen Akasha. Each command here is one line, its arguments, its input and its output; what it means is the spec its output row names.

How far an implementation searches before it leaves a question undecided is a matter of the machine, and the one who waits decides how long is worth it. So the bounds are set here, beside the command that works under them: by a file for every run and by an option for one, and never in the world, which says the same whoever reads it.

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
| `akasha --version` | none | `{"version": <version>, "specification": <version>}`: the release of the implementation, and the version of this specification it is written to, which is the implementation's version of [AKASHA-7](../AKASHA-7/SPEC.md#the-world), each text of the grammar given there |
| `akasha help`, `akasha --help` | none | text: each command with its arguments, input and output in a line, the names of the questions, each resource limit with its default and what it counts, the config file and the precedence of a limit's values, and the exit statuses |
| `akasha help <command>`, `akasha <command> ... --help` | none | text: the command's arguments, input and output, and the form of its output with each field Akasha writes in it and what that field holds, a value the author gives, such as an attribute's value, a role or a summary, by its form alone; for `apply` each record type with its fields and the forms of their values ([AKASHA-1](../AKASHA-1/SPEC.md#records)), the impact and the refusal at each phase ([AKASHA-1](../AKASHA-1/SPEC.md#refusals)), and for `ask` each question with the form of its input and of its answer ([AKASHA-6](../AKASHA-6/SPEC.md)) |

`apply`, `ask` and `import` also take `--limit <name>=<value>`, which sets a resource limit (Resource limits). A command's options, `--dry-run`, `--with <batch file>` and `--limit <name>=<value>` where it takes them, follow its other arguments in any order, `--dry-run` and `--with` each at most once.

A command line whose first argument names a command and any later argument is `--help` is that command's help, whatever its other arguments. `help` writes text, for the caller and in English, and exits 0; its wording is the implementation's. Every other command writes one JSON value to standard output, in the indented form of [AKASHA-7](../AKASHA-7/SPEC.md#text-forms) followed by one line break and of the form the spec its output row names gives, and exits 0 when it answers, the batch is accepted or what it makes is made, and 1 when it refuses. It exits 2, writes nothing to standard output and writes one line to standard error saying which of these it met, when:

- its command-line arguments are not of the forms above, a `<question>` that [AKASHA-6](../AKASHA-6/SPEC.md#questions) does not name among them;
- the `<world>` of `init` or `import`, or the `<folder>` of `export`, already exists;
- the `<world>` of another command is not a folder, or the `<folder>` of `import` is not a folder;
- a file it must read cannot be opened, or a file or folder it must make cannot be made.

A command that meets one of these exits 2 whatever it would refuse. It leaves nothing it began to make. Standard input or a `--with` file that is not JSON ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) is input not of its form: a batch refuses at the shape phase with one reason, `field` `""`, `problem` `"form"` and every other field `null`, and a question as [AKASHA-6](../AKASHA-6/SPEC.md) gives.

### Resource limits

Deciding a truth, or whether the records allow a history, can take work that grows exponentially with the time constraints that have more than one way to hold, so an implementation bounds its work ([AKASHA-2](../AKASHA-2/SPEC.md#truth)). Each bound is a **resource limit**: a count of one kind of the implementation's work, such as the branches one search for a history visits, the solutions it collects to read ranges from or the rounds it tightens a network for, past which that work stops. An implementation names each resource limit it puts on its work by what it counts, in lower-case words joined by `_`, and sets each on its own, so that none moves with another. Which limits an implementation has and their defaults are its own, being bounds of the machine and not facts of a world, and `help` lists each with its default and what it counts. A bound on what the input may be, such as how deep JSON nests or how large a number is ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)), is not a resource limit.

A limit's value is a positive integer of at most 2^53 - 1. From the lowest precedence to the highest, it is:

1. its default;
2. the value the config file gives it (below);
3. the value `--limit <name>=<value>` gives it, with `<value>` in decimal digits without a leading zero.

`apply`, `ask` and `import` take `--limit` any number of times, each name at most once. A `--limit` that names no limit of the implementation, names one a second time or gives a value of any other form is a command line not of the forms above.

The **config file** is `akasha/config.toml` in the folder `XDG_CONFIG_HOME` names where that is an absolute path, and otherwise `.config/akasha/config.toml` in the folder `HOME` names. Where there is no file, it gives no limit a value. It is UTF-8 text in a subset of TOML (TOML v1.0.0). Each of its lines, which end at U+000A or at U+000D U+000A, is of this grammar:

```
line    = blank [ header | setting ] blank [ comment ]
header  = "[" blank "limits" blank "]"
setting = name blank "=" blank value
value   = digit { [ "_" ] digit }
blank   = { U+0020 | U+0009 }
comment = "#" { any character but a line break }
```

A `name` is a limit's name, a `digit` is `0` to `9`, a `value` is read without its `_` and does not begin with `0`, and every setting follows the header.

```toml
# Decide more, at the cost of time.
[limits]
visits = 2_000_000
solutions = 256
```

Only a command that takes `--limit` reads the file. Where the file cannot be read, or a line of it is not of these forms, such as a table other than `[limits]`, a header or a name given twice, a name of no limit of the implementation or a value that is not a positive integer of at most 2^53 - 1, the command exits 2 as for a command line not of the forms above, and its one line on standard error names the file and the line.

Resource limits change how much is decided, never what is decided. Raising any one limit, the others unchanged, goes at least as far, unless another limit stops the work the raised one lets through, and the output then names that limit in `limits_reached`: a reading made exact where a looser one stood may take more of another kind of work, such as the visits of a search over more alternatives. Where it goes at least as far:

- a truth `"true"`, `"false"` or `"open"` under one value is the same under every larger one, and a truth `"undecided"` may be decided under a larger one, as may the instants a `fit` holds as undecided and the grounds of an item that holds none as its search is bounded ([AKASHA-6](../AKASHA-6/SPEC.md));
- the time phase refuses only where it has found that the records allow no history ([AKASHA-2](../AKASHA-2/SPEC.md#truth)), so a larger value may refuse a batch that a smaller one accepts, and never accepts one that a smaller one refuses;
- an output that reached no limit (below) is the same under every larger value.

An output of `apply`, `ask` or `import` **reached a limit** where some of the work that made it stopped at a resource limit: a search for a history, or any reading or search behind the output, that stopped before it was done. Work that stopped does not count where what the output takes from it is shown to be what that work done in full gives: a range read from a search for histories that stopped is exact where a second search, which passes over the histories that lie within the range found so far, is done. An output that reached a limit holds `limits_reached` as a member of its top-level object, beside the members its form gives: an array of the names of the limits that stopped some of its work, each once, in ascending order as JSON text, such as `"limits_reached": ["solutions", "visits"]`. An output that reached no limit does not hold `limits_reached`. In an output that reached a limit:

- a truth `"undecided"` may be one that raising the limits `limits_reached` names decides, where in an output that reached no limit it is one the implementation leaves undecided under any limits;
- a time refusal names a set of records that allows no history, which may hold more than a minimal one or be another than larger limits find ([AKASHA-1](../AKASHA-1/SPEC.md#validation));
- a range, length or age ([AKASHA-8](../AKASHA-8/SPEC.md#ranges-lengths-and-ages)) is an outer bound: every history the records allow lies within it, and it may be wider than the exact one, and so may the entries an impact lists as moved ([AKASHA-1](../AKASHA-1/SPEC.md#acceptance));
- a list read from where points may lie, such as the `by` of a refusal's `fluents` ([AKASHA-1](../AKASHA-1/SPEC.md#refusals)), may hold more than the exact one;
- an order `"open"` ([AKASHA-1](../AKASHA-1/SPEC.md#acceptance)), and the order of a `timeline`, may be one that larger limits settle;
- an acceptance may be one that larger limits refuse.

The impact of a batch compares the world before and the world after, each read under the command's resource limits ([AKASHA-1](../AKASHA-1/SPEC.md#acceptance)), so a truth it lists as changed between two of `"true"`, `"false"` and `"open"` was changed by the batch and not by the limits. One that is `"undecided"` on either side may differ by the limits alone, as the batch may have left more to search. `ask` does not hold a stored world to the phases again ([AKASHA-7](../AKASHA-7/SPEC.md#reading-and-changing-the-world)). It finds the histories the world's records allow, under its own resource limits, only where the question reads them. A question without marks that reads none finds none, so no work stops in finding them: `record` of a record that is no event, `find` and `search` whose `select` holds neither `place` nor `during`, and `fit`, which places its point by the records alone. A world accepted under some limits may have no history under larger ones, and a question that reads its histories then refuses with the time phase's refusal.

## Interactions

The store each command reads and writes, the transaction it works in and the text forms of its output are [AKASHA-7](../AKASHA-7/SPEC.md). The batch, its phases, the refusal and the impact are [AKASHA-1](../AKASHA-1/SPEC.md). The questions are [AKASHA-6](../AKASHA-6/SPEC.md).

## Alternatives considered

**One limit that every other grows with.** One option, the visits of a search, could set every bound, each grown in proportion to it, so that a reader turns one dial. But the bounds count different work: raising all of them to lift one that stopped a search spends time on the rest, and a reader told only that the output reached a limit cannot tell which to raise. Rejected: each limit is set on its own and named by what it counts, and `limits_reached` names the ones that stopped work.

**A mark on each item a limit stopped.** A truth or a range could say itself that a limit stopped the work behind it. The reader's choice is the same either way, to raise a limit or to ask narrower, and the parts of one output share the searches behind them, so a limit that stops one reading may loosen several items at once. One member on the output says what the reader acts on, and leaves every answer that reached no limit as it is.

**Limits as facts of the world.** The limits could be stored with the world, so that every reader of it works under the same ones. They bound the machine's work and not what the world holds: two readers on different machines may want different ones, and a world read under larger limits says nothing other than one read under smaller. They live with the user, in a config file and on the command line.

**A limit in seconds.** It fits how a reader waits, but the same question would be answered differently on a busy machine and an idle one, and two runs could not be compared. A count of work gives the same answer for the same limits on every machine.

**Prose output for people.** The usual reader of a command's output is a program, an LLM session that records and checks. A person reads JSON through a viewer, and prose for people can be made from the JSON; the other way round needs a parser for prose. `help` is the one command written for a reader, since it is read before anything is asked.

## Notes

**Note.** A caller that gets a truth `"undecided"`, or an output that reached a limit, can go further three ways: ask again with the limits `limits_reached` names raised, by `--limit` or in the config file; ask `truth` with `subset` naming the records that bear on it, such as the events `timeline` gives for a person, a place or a period ([AKASHA-6](../AKASHA-6/SPEC.md#items)); or ask a narrower question, such as a `truth` of one item rather than `claims` of the whole world. Small limits answer quickly, and what they decide stays decided under larger ones.

