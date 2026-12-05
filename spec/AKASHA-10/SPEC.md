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
| `akasha help`, `akasha --help` | none | text: each command with its arguments, input and output in a line, the names of the questions, and the exit statuses |
| `akasha help <command>`, `akasha <command> ... --help` | none | text: the command's arguments, input and output, and for `ask` each question with the form of its input ([AKASHA-6](../AKASHA-6/SPEC.md)) |

A command line whose first argument names a command and any later argument is `--help` is that command's help, whatever its other arguments. `help` writes text, for a reader and in English, and exits 0; its wording is the implementation's. Every other command writes one JSON value to standard output, of the form the spec its output row names gives, and exits 0 when it answers, the batch is accepted or what it makes is made, and 1 when it refuses. It exits 2, writes nothing to standard output and writes one line to standard error saying which of these it met, when:

- its command-line arguments are not of the forms above;
- the `<world>` of `init` or `import`, or the `<folder>` of `export`, already exists;
- the `<world>` of another command is not a folder, or the `<folder>` of `import` is not a folder;
- a file it must read cannot be opened, or a file or folder it must make cannot be made.

A command that exits 2 leaves nothing it began to make. Standard input or a `--with` file that is not JSON ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) is input not of its form: a batch refuses at the shape stage with one reason, `field` `""`, `problem` `"form"` and every other field `null`, and a question as [AKASHA-6](../AKASHA-6/SPEC.md) gives.

## Interactions

The store each command reads and writes, the transaction it works in and the text forms of its output are [AKASHA-7](../AKASHA-7/SPEC.md). The batch, its stages, the refusal and the impact are [AKASHA-1](../AKASHA-1/SPEC.md). The questions are [AKASHA-6](../AKASHA-6/SPEC.md).

## Alternatives considered

**Prose output for people.** The usual reader of a command's output is a program, an LLM session that records and checks. A person reads JSON through a viewer, and prose for people can be made from the JSON; the other way round needs a parser for prose. `help` is the one command written for a reader, since it is read before anything is asked.

## Notes

