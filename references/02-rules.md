# Java coding rules

These rules apply to every service on Java 17 or newer and Spring Boot 3 or 4 (or a later Boot line that still runs on Java 17+). Maven and Gradle are both valid. Versions and starters: `01-versions.md`.

## Stack

- Detect the build (`pom.xml` or `build.gradle` / `build.gradle.kts`) and the Java toolchain. Do not assume Java 26, Boot 4, or Maven.
- New service with no version named: Java 25 and current Boot 4, from the matrix. New service with no build named: Maven. Use Gradle when the user asks, or when the repo is already Gradle. Stay on the DSL the repo already uses.
- One database per service: MongoDB or PostgreSQL/MySQL. Redis is a cache or coordination store, not the system of record, and only when the service already uses it or the task asks for it.
- RabbitMQ for events that can complete later, unless the service already uses Kafka. Do not mix their semantics (`34-messaging.md`). Resilience4j for circuit breakers.
- New configuration is YAML. Keep `application.properties` when that is the file the repository already uses.

## Language of the work

English for code, JavaDoc, commits, pull requests, and documentation.

## Commits

- Author: Emerson Lima, emersondll@outlook.com. Set that identity on this repository only, and only when committing. Never change global git config.
- No `Co-Authored-By` trailer and no mention of an assistant in repository text.
- Conventional Commits in English.
- `./mvnw verify` or `./gradlew check` is green before a commit. Never commit to `main`.

## Code

- DTOs, requests, and responses are records, with JavaDoc `@param` on every component.
- Constructor injection.
- Methods at most 30 lines. Types at most 300 lines. Methods take at most 3 parameters; extra data becomes a record.
- `@Slf4j` is always allowed. If any class already uses Lombok, keep it and match that style on new classes of the same kind. If the project has no Lombok, do not add it except `@Slf4j`.
- Shared messages and shared data values go in `common/util/AppConstants`. See `32-logging.md`.

## Database

- MongoDB: `String` id, `MongoRepository`, `@Document`.
- JPA: `Long` id, `JpaRepository`, one migration tool (Flyway on a new service, Liquibase if it is already there), `ddl-auto: validate`.

## OpenAPI

- Annotations (`@Tag`, `@Operation`, `@ApiResponse`, `@Schema`, `@Valid`) are valid.
- A static `openapi.yaml` is also valid.
- Keep the style the project already uses. One source of truth per operation.

## Logs

- No PII and no secrets. Log an id.
- Trace id comes from the MDC pattern. Put it on an outbound header when the other side must correlate the call.
- INFO for the outcome, WARN for a handled failure, ERROR once for the unexpected failure.

## Tests

- Jupiter and Mockito as the Boot parent manages them. `@MockitoBean` on Boot 3.4 and Boot 4. `@MockBean` only on Boot 3.3 and earlier.
- Line coverage: 80% overall, 90% services, 70% controllers.
- Branch coverage: 70% on domain and service code you change.
- Testcontainers for persistence and messaging. e2e on critical paths, tagged `e2e`, run with Failsafe.
- PIT mutation score at least 70% on domain and services for a new service. Do not lower the score of a class you touch.

## Messaging

- The caller who needs the business result now gets a synchronous call with a timeout, a breaker, and an idempotency key. A card charge is synchronous. The saga around it is asynchronous.
- Outbox when the database write and the event must commit together. Consumers are idempotent through an inbox. At-least-once delivery. Dead-letter after retries. Reprocess only through the inbox.

## Configuration shape

Base `application.yml` does not embed secrets and does not default `GATEWAY_TOKEN`. Sampling is 1.0 in dev and test, and 0.1 in prod. See `24-profiles.md`.

## Where to go next

| Task | File |
|---|---|
| Versions | `01-versions.md` |
| Tests, e2e, mutation | `workflows/run-tests.md` |
| Refactor | `workflows/refactor.md` |
| Docs | `workflows/write-docs.md` |
| Generate OpenAPI and apply JavaDoc | `workflows/generate-openapi.md` |
| Gradle | `26-gradle.md` |
| Maven beyond the single POM | `27-maven-advanced.md` |
| Engines, Redis, Liquibase, deadlocks | `33-data.md` |
| Kafka, inbox, redrive | `34-messaging.md` |
| OAuth2, JWT, Keycloak | `35-identity.md` |
| Failure scenarios | `36-scenarios.md` |
| Extra test libraries | `37-more-tests.md` |
| WebFlux, Batch, Helm, other CI | `38-platform.md` |
| Logs and `AppConstants` | `32-logging.md` |
