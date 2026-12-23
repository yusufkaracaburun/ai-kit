---
name: sql-style
description: SQL style — explicit joins, no SELECT *, parameterised queries always
applies_to:
  frameworks: []
  languages: []
  architectures: ["backend"]
universal: false
default_mode: always-on
paths: ["**/*.sql", "database/**", "prisma/**", "**/migrations/**"]
weight: low
repo_age_min_years: 0
---

# SQL style

SQL gets read more than it gets written. Optimise for the reader.

## Selects

- **Never `SELECT *`** in raw SQL. Name every column. ORM full-model loads
  are fine.
- Alias tables with one or two letters (`users u`, `orders o`). Long
  aliases obscure the join.
- Compute derived values inline if used once; promote to a CTE or view if
  used twice.

## Joins

- **`JOIN` is `INNER JOIN`.** Spell it for `LEFT`, `RIGHT`, `FULL` —
  never rely on implicit join type.
- **Always explicit `ON`** — no `USING(...)` (column names lie eventually)
  and never `,`-style cross joins by accident.
- Multi-table joins read top-down: the leftmost table is the anchor;
  joined tables flow downward.

## Predicates

- One condition per `AND` / `OR` line; align operators.
- `IN (...)` for static lists; subquery `IN (SELECT ...)` is fine; **avoid
  correlated subqueries** in hot paths — rewrite as a join + aggregate.
- Date ranges: `>= start AND < end` (half-open), never `BETWEEN` for
  timestamps (off-by-one ambiguity on the upper bound).
- `NULL` is not equal to anything, including `NULL`. Use `IS NULL` /
  `IS DISTINCT FROM`.

## Mutations

- `INSERT INTO t (cols) VALUES (...)` — explicit column list, never
  positional `INSERT INTO t VALUES (...)`.
- `UPDATE` / `DELETE` always have a `WHERE`. CI / pre-commit can reject
  unbounded mutation statements.
- On Postgres, `RETURNING ...` reads the new state in the same round trip.

## Safety

- **Parameterised queries always.** `WHERE id = $1`, never
  `WHERE id = '${id}'`. SQL injection is one of the most preventable
  classes of bug.
- Migrations are forward-only in the production phase (see
  `project-lifecycle`); rollback = a new migration.
- On large tables, batch updates and build indexes online. Postgres:
  `CREATE INDEX CONCURRENTLY`, which cannot run inside a transaction, so turn
  off the migration's transaction. MySQL (InnoDB):
  `ALGORITHM=INPLACE, LOCK=NONE` (FULLTEXT and SPATIAL indexes do not allow
  `LOCK=NONE`).

## Don't

- Don't ship multi-statement SQL in one query string from app code; the
  driver behaviour differs across libraries.
- Don't use `ORDER BY <integer>` for column position — fragile to schema
  changes. Order by the named column.

## See also

- [`prisma.mini.md`](./prisma.mini.md) — same principles via ORM.
- [`api-design.mini.md`](./api-design.mini.md) — pagination patterns.
