# Data engines, consistency, and recovery

Detect the database from the build and the configuration. One database per service. MongoDB follows `22-mongodb.md`. JPA follows `23-jpa.md`. This file is the engine-specific and consistency work those files do not cover.

Do not add a second database, Redis, or a second migration tool unless the task asks or the project already has it.

## PostgreSQL

- Driver: `org.postgresql:postgresql`, runtime scope. URL `jdbc:postgresql://host:5432/db`.
- Dialect is the one Boot auto-configures for that driver. Do not pin a dialect class unless the project already does.
- Primary keys are `bigint` generated identity, mapped as `Long`.
- Case-sensitive identifiers. Quote nothing unless the existing schema already quotes it.
- Indexes for every column used in a filter, join, or uniqueness check (`23-jpa.md`). Partial indexes are allowed when the query is partial. Name them `idx_<table>_<columns>`.
- A unique constraint backs a uniqueness rule. A unique index alone is not the error contract: catch the constraint violation and raise `ConflictException` (409), not a 500.

## MySQL

- Driver: `com.mysql:mysql-connector-j`, runtime scope. URL with `characterEncoding=utf8` and a server timezone of UTC.
- Primary keys are `bigint`, mapped as `Long`.
- InnoDB is required. MyISAM is not used.
- The same index and constraint rules as PostgreSQL. Identifier length limits are tighter. Keep names short.
- Do not write PostgreSQL-only SQL (`RETURNING`, partial indexes, `ON CONFLICT`) into a MySQL migration. Keep vendor SQL in that engine's migration directory, or write ANSI SQL both accept.

## JDBC

Use Spring Data JPA or Spring Data MongoDB. Drop to `JdbcClient` or `JdbcTemplate` only for a query the repository cannot express, in the same repository adapter. Do not open a `DriverManager` connection. Bind parameters. Never concatenate a request value into SQL.

A native query still needs the index from `23-jpa.md`. Paginate it. Do not `SELECT *` for a list.

## Transactions, isolation, locking

`@Transactional` on the service method that writes. Read-only queries use `@Transactional(readOnly = true)`. No HTTP or broker call inside the transaction.

Isolation:

| Level | When |
|---|---|
| Default (read committed on PostgreSQL and MySQL InnoDB) | Ordinary creates and updates |
| `REPEATABLE_READ` | A method that reads a set and then writes based on that set, and lost updates are not acceptable |
| `SERIALIZABLE` | Rare. Only when a phantom read would commit a wrong total. Expect serialization failures and retry the transaction |

Do not raise isolation on every method.

Optimistic locking is the default for concurrent updates of one row: JPA `@Version`, or a MongoDB version field the repository checks. A conflict becomes 409 `CONFLICT`. Do not overwrite a row the caller has not seen.

Pessimistic locking (`PESSIMISTIC_WRITE`) only for a short critical section that optimistic locking cannot cover, such as a balance update that must not retry forever. Keep the transaction short.

## Deadlocks

A deadlock is a database error (PostgreSQL `40P01`, MySQL 1213), not a stuck thread to kill by restarting first.

- Lock rows in a stable order, the same order in every method (for example by primary key).
- Keep transactions short. No remote call inside them.
- On a deadlock, retry the transaction a small number of times with jitter, and only when the operation is idempotent or the retry is the whole transaction. Then fail with 503 `DEPENDENCY_UNAVAILABLE`.
- Log the id and the SQL state. Do not log the full row.
- Test with two threads taking the locks in opposite orders only in a concurrency test (`37-more-tests.md`), then fix the order. Do not leave the opposite order in production code.

## Connection pools

Hikari is the pool Boot configures. Set `maximum-pool-size`, `minimum-idle`, and `connection-timeout` in the prod profile. The pool size is smaller than the database's connection limit divided by the number of instances. A timeout from the pool is a 503, not a 500 with a stack in the body. Do not hold a connection while calling another service.

## Migrations and rollback

One tool. Flyway for a new JPA service. Liquibase if `liquibase-core` is already a dependency. Mongock for MongoDB. Never `ddl-auto: update` in prod. `ddl-auto: validate`.

Flyway: `src/main/resources/db/migration/V<YYYYMMDDHHMMSS>__<description>.sql` (`23-jpa.md`). Versions only increase. Do not edit a migration that has run.

Liquibase: `src/main/resources/db/changelog/db.changelog-master.yaml` includes versioned files. One change set per change, with an author and an id. Do not add Flyway beside it.

Rollback of a schema change is expand then contract:

1. Add the new column or collection field as optional.
2. Deploy code that writes both and reads the new one.
3. Backfill.
4. Deploy code that stops reading the old one.
5. A later migration drops the old column.

A migration that drops or renames in the same release as the code switch cannot be rolled back by redeploying the previous image. Do not do that. The previous image must still start against the expanded schema.

Take a backup before a destructive change. If a migration fails, fix forward with a new version. Do not edit the failed version after it was applied to a shared environment.

## Redis

Redis is a cache, a rate-limit window, an idempotency store, or a lock. It is not the system of record. Add `spring-boot-starter-data-redis` only when the service already uses Redis or the task asks for one of those jobs.

- Keys are namespaced: `{service}:{purpose}:{id}`.
- Every key has a TTL. A key with no TTL is a leak.
- Values are ids or small records, not entities with PII beyond what the purpose needs. Do not log the value.
- Cache invalidation is explicit on the write that changes the source of truth.
- A Redis outage must not lose the database write. The request fails or bypasses the cache. It does not write only to Redis.
- Testcontainers `redis` image when Docker is available. Do not use an embedded Redis that hides eviction and TTL.

## Connection and query failures

A connection refusal, a timeout, or a pool exhaustion is infrastructure (`19-errors.md`): 503 `DEPENDENCY_UNAVAILABLE`, ERROR log once, transaction rolled back. Readiness goes down when the database health indicator fails. Liveness stays up if the process is alive.

N+1 and pagination: `09-performance.md` and `21-pagination.md`.
