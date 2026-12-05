# AKASHA-7: The store and the command line

Status: draft

## Summary

A world is kept as a folder, its bundle, whose SQLite database `world.db` holds its records, the log of its accepted batches and its version in tables this spec gives. Whoever writes to it, an author or an LLM session, does so through one command line, `akasha`, whose commands are the batch of [AKASHA-1](../AKASHA-1/SPEC.md), the questions of [AKASHA-6](../AKASHA-6/SPEC.md), and an export and an import that carry a world as text in one fixed format. Every command reads its input as JSON and writes its answer as JSON, so a program can act on it without parsing prose.

## Motivation

The specs before this one say what a world holds and answers, not where it lives or how it is reached. Two implementations could keep a world in stores of their own, and a recorder that worked with one could not move to the other. So the store is given here down to its tables and columns, and each implementation reads a world another wrote.

Every change to a world goes through `akasha apply`, and a batch is kept whole or refused whole ([AKASHA-1](../AKASHA-1/SPEC.md)). That is a transaction, and a SQLite database gives one: a batch's writes are kept together or not at all, a second writer is kept out while the first works, and a reader sees the world before a batch or after it, never part of one. A world kept as a folder of text files had to build the same by hand, from a lock file, a staging folder, a completion marker, a write-out to the storage device at each step, and finishing a stopped batch on the next run, and each of those steps was one more place two implementations could differ. A record file could also be edited in any text editor, past every stage, so every command had to hold the whole world to the stages before it did anything else. Record ids had to be file names on every system the world was kept on, which bound the store to what every file system allows, its case folding and the names Windows reserves; in one database an id is a key, and it names a file only in an export. And questions needed an index kept beside the files and checked against them, where in one database the index is a table written in the same transaction as the records.

A world outlives any tool that reads it: an author keeps it for years and versions it. The SQLite file format is documented openly ([the SQLite file format](https://www.sqlite.org/fileformat.html)), and the US Library of Congress lists SQLite among its recommended formats for preserving datasets (its Recommended Formats Statement), so a world can be read without Akasha. What one database gives up is reading and editing records with any text tool, and per-record diffs and merges in version control. `export` writes a world as text in one fixed format, one file per record, for any text tool to read. The log keeps every accepted change in order with its rationale, and two authors exchange changes as batches, which `apply` validates against the world they reach, where a merge of two folders of record files joined changes no stage had seen together.

## Rules

### The world

A world is a folder, its **bundle**, that holds a file `world.db`, a database in the SQLite 3 file format. These tables of `world.db` are the world's:

| table | column | value |
|---|---|---|
| `akasha` | `version` | text: the version of this specification the world was last written with, of the grammar below |
| `records` | `id` | text: the record's id |
| | `record` | text: the record, a JSON text ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) whose value is an object with a member `id` equal to the row's `id` |
| `log` | `batch` | integer: the batch's place in the order accepted, from 1 |
| | `rationale` | text: the batch's `rationale` |
| | `ops` | text: the batch's `ops`, a JSON array ([AKASHA-1](../AKASHA-1/SPEC.md)) |
| | `added` | text: a JSON array of the ids the batch's impact lists under `records` with `change` `"added"` ([AKASHA-1](../AKASHA-1/SPEC.md#acceptance)), each a string, in ascending code point order |
| | `replaced` | the same, for `"replaced"` |
| | `deleted` | the same, for `"deleted"` |

`akasha` holds one row. `records` holds one row for each record of the world, and no two rows with one `id`. `log` holds one row for each accepted batch, and its `batch` values are 1 to the number of its rows.

```
version = number "." number "." number
number  = "0" | [1-9] [0-9]*
```

The three numbers are the major, the minor and the patch version, in decimal. Versions are compared by major, then minor, then patch, each as a number.

A value is text or an integer by its SQLite storage class, `TEXT` or `INTEGER`, whatever its column is declared as. A table of the world holds exactly the columns above, by name, however it is declared. `init` and `import` make a database whose text encoding is UTF-8, with the tables declared as:

```sql
CREATE TABLE akasha (version TEXT NOT NULL);
CREATE TABLE records (id TEXT NOT NULL PRIMARY KEY, record TEXT NOT NULL);
CREATE TABLE log (batch INTEGER NOT NULL PRIMARY KEY, rationale TEXT NOT NULL, ops TEXT NOT NULL, added TEXT NOT NULL, replaced TEXT NOT NULL, deleted TEXT NOT NULL);
```

Akasha writes `record`, `ops`, `added`, `replaced` and `deleted` in the compact form ([Text forms](#text-forms)), and reads any JSON text in them.

A database may hold further tables, an implementation's own, such as an index or a cache. Such a table is derived from the world's tables, and is not read as the world: a command reads a world from `akasha`, `records` and `log` alone. An implementation rebuilds its own table before reading it wherever the table is missing or was derived from other contents of the world's tables than they now hold, and keeps with it what it needs to tell. A command that writes a world leaves a table it does not know as it is.

The bundle may hold further files and folders beside `world.db`. This version of the specification gives none of them a meaning: a command reads a world from `world.db` alone and leaves every other entry of the bundle as it is. An implementation may keep its own files there, derived from the world's tables as its own tables are, named after the implementation.

The world's tables are written by Akasha's commands alone. What another program writes to them has passed no stage, and beyond the refusals of a bundle that is not a world (below), nothing here decides what a command answers on a world so written.

**Note.** A world's bundle is named with the extension `.akasha`, such as `sollae.akasha`, so that what it is shows in its name; a system that knows the extension, such as macOS once an application declares it as a package, shows the bundle as one item. Akasha reads what a bundle holds and not its name, so no command refuses another name. A world is a bundle and not one file so that what a world comes to hold beyond its records, such as media too large for a database or an index kept as files, has a place without changing the form of a world. The cost is that a bundle is copied and sent as a folder, which a system that does not know the extension shows as one, and an archive such as zip is how it travels as one file. A batch is still written in one SQLite transaction, since `world.db` alone holds the world. An export ([Export and import](#export-and-import)) is the text form, for reading and comparing a world.

### A bundle that is not a world

Every command but `init` and `import` reads its world before anything else, `apply` once it holds the write lock ([Reading and changing the world](#reading-and-changing-the-world)), in this order, and stops at the first refusal:

1. Where the bundle holds no file `world.db`, or `world.db` is not a SQLite database, it refuses at the shape stage with one reason: `file` `""`, `field` `""`, `problem` `"form"`.
2. Where the table `akasha` holds the column `version` and exactly one row, and that row's `version` is text of the grammar above and later than the implementation's version, it refuses at the shape stage with one reason: `file` `akasha`, `field` `/version`, `problem` `"version"`. It reads nothing more of the file.
3. Where `world.db` is not of the forms above, it refuses at the shape stage with one reason for each fault:

| fault | `file` | `field` | `problem` |
|---|---|---|---|
| a table of the world is not in the database | the table's name | `""` | `"missing"` |
| a table of the world lacks a column given above | the table's name | `/<column>` | `"missing"` |
| a table of the world holds a column not given above | the table's name | `/<column>` | `"extra"` |
| `akasha` holds no row or more than one | `akasha` | `""` | `"form"` |
| a value of a row is not of its column's form | the row | `/<column>` | `"form"` |
| two or more rows of `records` hold one `id` | `records/<id>` | `/id` | `"form"` |
| the `batch` values of `log` are not 1 to the number of its rows | `log` | `/batch` | `"form"` |

A row is named in `file` as `akasha` for the row of `akasha`, `records/<id>` for a row of `records` whose `id` is text, `log/<batch>`, with `batch` in decimal, for a row of `log` whose `batch` is an integer, and by its table's name alone where the column that would name it is not of its form. Every reason has `op` and `id` `null`, and no two of a refusal's reasons are equal. `field` is a JSON Pointer within the table, or within the row read as an object whose members are its columns. A reason at the shape stage about a record of the world, found by the stages (below), has the record's row, `records/<id>`, in `file`.

### Reading and changing the world

A command reads the world within one SQLite transaction, so it reads the world as an accepted batch left it, never part of one.

`apply` without `--dry-run` takes the world's write lock, the lock SQLite takes for `BEGIN IMMEDIATE`, before it reads the world, and holds it until it has written the batch or refused it. Where another command holds the write lock, it refuses at the shape stage with one reason, `op` `null`, `id` `null`, `file` `""`, `field` `null`, `problem` `"locked"`, and changes nothing. No other command takes the write lock, and none refuses for it: where SQLite makes a command that reads wait for an `apply` that is committing, or an `apply` that is committing wait for the commands reading, each waits.

`apply` accepts a batch in one transaction: it inserts a row into `records` for each id the impact's `records` part lists as `"added"`, writes the copy's record into the row of each id listed as `"replaced"`, deletes the row of each id listed as `"deleted"`, inserts the batch's row into `log` with `batch` one more than the greatest there or 1 where `log` is empty, writes the implementation's version into `akasha` where it is later than the world's, and commits. It writes the impact only once the transaction is committed and written out to the storage device. A refused batch and a dry run write nothing.

The records of a world passed the stages of [AKASHA-1](../AKASHA-1/SPEC.md) under the world's version when the batch that left them was accepted, and a command does not hold them to the stages again, with one exception. Where the world's version is earlier than the implementation's, `apply` and `ask`, once they have read the world, hold it as stored to the stages. A world that does not pass them refuses `ask` with the refusal of the first stage it fails, which has no `impact`. `apply` validates the world its batch leaves as usual, so a batch that repairs the world is accepted.

### Text forms

Akasha writes a JSON value in one of two forms. In the **indented form**:

- An object is `{`, a line break, its members, `,` and a line break between each two, a line break and `}`. Its members are in ascending code point order of their names, and each is its name as a string, `: ` (a colon and one space) and its value.
- An array is `[`, a line break, its elements in order, `,` and a line break between each two, a line break and `]`.
- An empty object is `{}`, and an empty array `[]`.
- Each member and element starts its line with two spaces more than the line that opens the object or array holding it, and the closing `}` or `]` with as many as that line.
- A string is `"`, its characters and `"`. Of its characters, `"` is written `\"`, `\` is written `\\`, U+0008, U+0009, U+000A, U+000C and U+000D are written `\b`, `\t`, `\n`, `\f` and `\r`, every other character from U+0000 to U+001F is written `\u00` and two lower-case hex digits, and every other character is written as itself in UTF-8.
- A number is its value in decimal: `-` when it is below 0, the digits of its integer part without leading zeros (`0` when there are none), and, when the value has a fraction, `.` and the digits of the fraction without trailing zeros. No exponent is written.
- `true`, `false` and `null` are written as themselves.
- A line break is U+000A.

The **compact form** is the indented form with no line breaks and no spaces outside strings: an object's members are separated by `,` alone and each name from its value by `:` alone, and an array's elements by `,` alone.

A file written in the indented form ends with its value and one line break.

### Export and import

An **export** is a folder:

| path | holds |
|---|---|
| `akasha.json` | `{"akasha": <version>}`: the world's version |
| `records/<id>.json` | the record with that id, one file for each record of the world |
| `log.jsonl` | one line for each row of `log`, in the order of `batch`: `{"rationale": <string>, "ops": [<op>], "added": [<id>], "replaced": [<id>], "deleted": [<id>]}`, the row's values |

These are the export's files: `akasha.json`, `log.jsonl`, and every file in `records/` whose name ends in `.json`. No other file in the folder is read as the export.

`export` writes the export of a world: `akasha.json` and each record file in the indented form, a record file holding a value equal ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) to the row's record, and each line of `log.jsonl` in the compact form with its members in the order of the table above, followed by one line break. A world with an empty `log` has an empty `log.jsonl`. `export` writes nothing else into the folder.

`import` reads an export in any formatting. `log.jsonl` is read as the array of its lines' values: its lines are its text split at each line break, with the empty text after the last line break dropped. A folder is not an export when it lacks `akasha.json`, `log.jsonl` or `records/`, when `akasha.json`, a record file or a line of `log.jsonl` is not JSON ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)), when `akasha.json` is not of its form, when a record file's value is not an object with a string `id` equal to the file's name without `.json`, or when a line of `log.jsonl` is not of its form above, with each array holding each id once, in ascending code point order. Where the folder is not an export, `import` refuses at the shape stage with one reason for each fault: the path of the file or folder relative to the export's folder, with `/` between names, in `file`; `op` and `id` `null`; `field` `""` for a file, and `/<n>` for the line of `log.jsonl` at index *n*, from 0; and `problem` `"missing"` for a file or folder that is not there and `"form"` otherwise. Otherwise, where the export's version is later than the implementation's, `import` refuses at the shape stage with one reason, `file` `akasha.json`, `field` `/akasha`, `problem` `"version"`.

Otherwise `import` validates the export's records as one batch applied to an empty world, whose `ops` put each record, in ascending code point order of their ids, and refuses as `apply` refuses ([AKASHA-1](../AKASHA-1/SPEC.md)), each reason at the shape stage about a record with its file's path in `file`. A batch it accepts makes the world: `akasha` holding the implementation's version, a row of `records` for each record, and a row of `log` for each line of `log.jsonl`, with `batch` the line's index plus 1. The ids and operations in `log.jsonl` are not looked up or applied. A refused import makes nothing.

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
| `akasha help <command>` | none | text: the command's arguments, input and output, and for `ask` each question with the form of its input ([AKASHA-6](../AKASHA-6/SPEC.md)) |

`help` writes text, for a reader and in English, and exits 0; its wording is the implementation's. Every other command writes one JSON value to standard output, of the form the spec its output row names gives, and exits 0 when it answers, the batch is accepted or what it makes is made, and 1 when it refuses. It exits 2, writes nothing to standard output and writes one line to standard error saying which of these it met, when:

- its command-line arguments are not of the forms above;
- the `<world>` of `init` or `import`, or the `<folder>` of `export`, already exists;
- the `<world>` of another command is not a folder, or the `<folder>` of `import` is not a folder;
- a file it must read cannot be opened, or a file or folder it must make cannot be made.

A command that exits 2 leaves nothing it began to make. Standard input or a `--with` file that is not JSON ([AKASHA-1](../AKASHA-1/SPEC.md#json-values)) is input not of its form: a batch refuses at the shape stage with one reason, `field` `""`, `problem` `"form"` and every other field `null`, and a question as [AKASHA-6](../AKASHA-6/SPEC.md) gives.

## Interactions

The batch, its stages, the impact report and the revision history the `log` table holds are [AKASHA-1](../AKASHA-1/SPEC.md), and so is the id grammar the export's file names rest on. The questions are [AKASHA-6](../AKASHA-6/SPEC.md). What each record holds is the spec of its type.

## Alternatives considered

**A folder of text files as the store.** An earlier draft kept a world as one JSON file for each record and a log file, so that any text tool could read it and version control could show and merge a change to one record. The reviews r1 and r2 found what it cost. Moving several files into place is not atomic as a group, so a reader could see half a batch, an `apply` that stopped could leave half of one in the canon, and two `apply` runs could both be accepted into a world neither had validated. Making the folder transactional took a lock file, a staging folder with a manifest and a completion marker, a write-out to the storage device at each step, and finishing or discarding a stopped batch on the next command, which a SQLite transaction gives. A record file edited by hand had passed no stage, so every command held the whole world to the stages before it answered. Ids had to be file names on every system Akasha runs on, and questions needed an index kept in step with the files. What the folder gave, text any tool reads, `export` gives, and what version control gave, a history of changes, the log and the exchange of batches give with every change validated.

**The database file alone as the world.** One file is copied, sent and backed up as one on every system, and everything a world holds now fits in its tables. But what a world will hold beyond records, such as media or files an index needs, would then change the form of a world, and every world already kept would have to be rewritten. A bundle holding the same database gives that a place from the start, at the cost of travelling as a folder.

**A database server, such as PostgreSQL.** It serves many writers over a network. Akasha is a local tool an author runs on their own world, and a server is a second program to install, run and keep, while a world in one bundle is copied, sent and archived as one.

**One text file for the whole world.** It can be replaced whole in one rename, and any text tool reads it. But every change rewrites all of it, so a change costs in proportion to the world rather than to the batch; writers still need a lock of their own; it can be edited in any text editor past every stage; and questions still need an index beside it.

**Prose output for people.** The usual reader of a command's output is a program, an LLM session that records and checks. A person reads JSON through a viewer, and prose for people can be made from the JSON; the other way round needs a parser for prose.

## Notes

**Note.** That an accepted batch outlasts a power cut rests on SQLite's own durability and on the storage device honouring a write-out. SQLite gives it with `PRAGMA synchronous = FULL` in either a rollback journal mode or WAL mode; `NORMAL` in WAL mode keeps the database whole but may lose the last transactions to a power cut. A lock held by an `apply` that stopped is released with its process, and SQLite rolls back the transaction it left in its journal when the world is next opened, so no command after it finds the world locked or holding part of a batch.

**Note.** In WAL mode SQLite keeps recent transactions in a file beside the database, `world.db-wal` in the bundle, until it copies them into `world.db`. A copy of `world.db` alone, made while that file holds transactions, lacks them, and a copy of the bundle made while a command writes may hold the two at different moments. `export`, or SQLite's backup, copies a world whole.

**Note.** `export` writes every file in one fixed form, so two exports of one world are equal byte for byte, and from one batch to the next an export changes only in the files of the records the batch added, replaced or deleted, in a new last line of `log.jsonl`, and in `akasha.json` where the version changes. A world kept under version control is versioned through its exports or its log, not through its database file, whose bytes follow SQLite's page layout and which version control can neither compare nor merge record by record.

**Note.** A world is changed by hand by exporting it, editing the text, and importing the result as a new world, which holds the edit to every stage.

**Note.** A command reads every row of `records` to hold the file to its forms, so every command costs at least in proportion to the world. Holding a world written under an earlier version to the stages costs a validation on every `ask` until an `apply` writes the implementation's version.

**Note.** The version is read before the other tables so that a later version may change them and still be refused as later, not as malformed.

**Note.** Two implementations' own tables may share one database. Naming each after its implementation keeps one from reading the other's as its own.

**Note.** The log keeps each batch's operations, so the history of a world is in the world: replaying the first *n* batches on an empty world gives the world after the *n*-th, an author can see what any batch did and why, and authors who share a world exchange batches, each validated where it is applied, rather than merging files.
