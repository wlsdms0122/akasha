# Store

A world is kept in one SQLite database. This page proves that a command leaves in it the world before a batch or the world after it, that a batch is written over the world it was accepted against, that a command which only reads changes nothing, and that an earlier world is brought to the last form of the tables by the steps it lacks.

## Notation

- `D` is the content of the database file, and `D0` what it is when a command opens it.
- `W(D)` is the world that `WorldReader` reads from `D`. It is not defined where the bundle [is not a world](../../spec/AKASHA-7/SPEC.md#a-bundle-that-is-not-a-world).
- A **body** is the work a caller hands to `Connection.read` or `Connection.write`. It ends by returning or by throwing.
- `m_1, ..., m_n` are the steps of `Migrator.store` in ascending order of their versions `v_1 < ... < v_n`. `T(v)` is what the tables are after every step whose version is at most *v*, taken in order from an empty database.
- `I` is the implementation's version.

What SQLite gives is assumed: a transaction is kept whole or not at all, also where the process or the machine stops within it. A connection inside a transaction reads one state of the file and its own writes. At most one connection holds the write lock.

## 1. The world before, or the world after

**Claim.** After `Connection.write` has run a body, the file holds `D0` with every write of the body where `Connection.write` returned, and `D0` where the body threw.

**Proof.** The body runs between `BEGIN IMMEDIATE` and `COMMIT`, on the connection's one handle, so all it writes is of one transaction. No operation of the store and no migration begins, commits or rolls back. Where the body returns, the next statement is the `COMMIT`, and `Connection.write` returns only once that has succeeded. Where the body throws, the next statement is a `ROLLBACK`, unless SQLite has rolled back already, which the handle tells. Should the `ROLLBACK` fail, or the process end before it, the transaction was not committed, and is undone when the connection closes or when the file is next opened. ∎

A `COMMIT` that fails throws as well, and the rollback after it is the same.

**Consequence.** `WorldBundle.write` is one such body: it reads the world, has the batch made, and writes the batch's records, its row of `log` and the version. A refusal is thrown from it. So a refused batch leaves `D0`, and an accepted one leaves all of its rows. The impact is the result of `Connection.write`, so it is given only after the commit.

## 2. The batch is written over the world it was accepted against

**Claim.** Where `apply` accepts a batch, the world the phases held with it is `W(D)` for the `D` that the batch's first write changes.

**Proof.** The write lock is taken by `BEGIN IMMEDIATE`, before the body runs, and is held until the `COMMIT`. Both the reading of the world and the writes are in the body. No other connection can write between them, and the body writes nothing before it has read the world but the steps of the migrator, which the reading sees. ∎

**Consequence.** The rows of `log` are numbered as the spec asks. `W(D)` is defined only where the `batch` values are 1 to the number *n* of the rows, and the row a batch adds takes one more than the greatest, which is *n* + 1. An import writes its rows into an empty table in the order of the export's lines, so the *k*-th takes *k*.

## 3. A command that reads changes nothing

**Claim.** `ask`, `export` and `apply --dry-run` leave the world's tables as they are.

**Proof.** Each reads the world through `Connection.read` alone, whose body runs with `query_only` on. SQLite refuses every statement that would change the database then, whatever the body asks for. ∎

The file itself can still change where a stopped writer left its journal beside it. From a rollback journal, which is what `init` and `import` leave a database with, SQLite undoes the transaction that was not committed. In a world set to a write-ahead log it copies into the file the transactions that were. Either way the world read is the one the last commit left, which is the world the claim speaks of.

## 4. The steps an earlier world lacks

**Claim.** Let the tables of a world of version *v* be `T(v)`. Then the body of a write finds them as `T(I)`, and a new world is made with `T(I)`. Where the write is committed, its version is `I`.

**Proof.** `migrate(from: v)` takes the steps with `v < v_i` in ascending order. Those with `v_i <= v` are the ones that made `T(v)`, so together they are all the steps in order, and leave `T(v_n)`. Every step's version is at most `I`, so `T(v_n)` is `T(I)`. A new database has no version and takes every step. `apply` writes `I` where the world's version is earlier, a world later than `I` is refused, and a new world is written with `I`. ∎

`v_1` is 0.0.0, the least version there is, so no world is asked to make the first tables again. Where `akasha` does not hold a version in one row no step is taken, and the reader refuses the world with its reasons.

**Consequence.** By claim 1 the steps are undone with the rest where the batch is refused.

## What keeps the assumptions

| assumption | kept by |
|---|---|
| A commit is on the storage device before it returns | `synchronous = FULL` and `fullfsync`, set by `Connection` as it opens |
| Nothing but `Connection` opens or ends a transaction | `Database` has no initializer outside `SQLiteKit`, so it is had inside a body alone; no statement of `Store/` is a `BEGIN`, a `COMMIT` or a `ROLLBACK` |
| Every step's version is at most `I`, and no two are equal | `MigratorTests` |
| A step that has shipped does not change, so that `T(v)` is one form | whoever changes the tables: the next change is a new step |

## Not proven

- What SQLite gives, and that the storage device keeps what it says it has written.
- How a command that only reads answers a world whose tables lack a step. There is one form of the tables so far, so there is none. The specification has to say it with the first change of the tables.
