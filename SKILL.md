---
name: java-spec
metadata:
  author: Emerson Lima
description: Enterprise standards for Java 17+ and Spring Boot 3 or 4, on Maven or Gradle. Use when writing or reviewing Spring Boot code, including MVC, an existing WebFlux, Batch, or Integration service, RabbitMQ or Kafka, PostgreSQL, MySQL, MongoDB, Redis, Flyway or Liquibase, OAuth2, JWT, or Keycloak, tests, Docker, Helm, and CI. Generates OpenAPI from the real controllers and applies JavaDoc. Does not add unused components or new patterns. Any Java release from 17 upward. Do not use it for Quarkus, Micronaut, Jakarta EE, or non-Java work.
---

# java-spec — Java 17+ / Spring Boot standards

Apply this spec to Java and Spring Boot work. The project language floor is Java 17. Java 21, 25, and newer releases are all in scope. Detect the project's Java and Boot versions and stay on them unless the user asks for an upgrade.

Speak and write English: code, JavaDoc, configuration comments, commits, pull requests, README files, and the short report at the end of the task.

Load only the references the task needs. Several are long. For versions, starters, and tool floors, `references/01-versions.md` wins over any pinned number in an older example.

## Conduct

Work from the code in the repository. Name the file, the method, and the rule. Do not add a class, interface, bean, or configuration that nothing calls. Do not introduce a design pattern the project does not already use. A pattern name is not a reason to add a type.

JavaDoc is part of the change. Every public type and public method you add or touch gets purpose, `@param`, `@return`, `@throws`, and `@author Emerson Lima` on the type, before you call the work done.

The OpenAPI document is generated from the mappings that exist. Follow `references/workflows/generate-openapi.md`. Do not document an endpoint the service does not implement.

## Detect context before writing

Read the build file and the profile files. `pom.xml` means Maven. `build.gradle` or `build.gradle.kts` means Gradle. Keep that tool (`references/25-maven.md` or `references/26-gradle.md`).

- Java level: `java.version`, `maven.compiler.release`, or the Gradle toolchain. Floor is 17. Any later release is valid. Use only language features that level allows (`references/01-versions.md`).
- Spring Boot: any Boot 3.x or Boot 4.x line, and a later Boot line that still runs on Java 17 or newer. Stay on the line the build declares. Starters, Jackson, test annotations, and Testcontainers packages differ. Copy them from the matrix.
- Database: MongoDB ids are `String`. JPA ids are `Long`, with `ddl-auto: validate`. A new JPA service uses Flyway. A service that already uses Liquibase stays on it (`references/33-data.md`).
- Lombok: `@Slf4j` is always allowed. If any class already uses Lombok (`@Data`, `@Builder`, `@Getter`, `@Setter`, `@Value`, `@RequiredArgsConstructor`, and the constructors that go with them), keep those annotations and use the same style on new classes of the same kind. Do not remove Lombok to satisfy a style rule. If the project has no Lombok, do not add it except `@Slf4j`. DTOs, requests, and responses are records.
- Spring Cloud train and plugin versions: the matrix. Do not copy a version from an example that names a different Boot or Java generation.
- Optional stacks are instructions for a service that already uses them, or for a task that asks for them. Do not add WebFlux, Batch, Spring Integration, Kafka, Redis, Liquibase, Keycloak, Helm, or a second CI system to a service that does not have that stack. Quarkus, Micronaut, and Jakarta EE are out of scope.

## Non-negotiable rules

**Code**
- Records for DTOs, requests, and responses, with JavaDoc on the record and `@param` for every component. No POJO DTOs.
- Constructor injection. No field `@Autowired`, `@Inject`, or `@Resource`.
- Methods at most 30 lines, types at most 300 lines. A method takes at most 3 parameters. When a call needs more data, pass a record. Constructors, record components, and `ErrorResponse.of` may exceed 3.
- Shared messages and shared data values live in `common/util/AppConstants` only when at least two types use them (`references/32-logging.md`). Do not create that class for a single use. A literal used by one type stays `private static final` on that type.
- JavaDoc on every public type and public method you add or change: purpose, parameters, return, exceptions. `@author Emerson Lima` on the type. Generate or update the OpenAPI file in the same change (`references/workflows/generate-openapi.md`).
- No wildcard imports. Services return records or DTOs, never persistence entities.
- Timestamps are `Instant` (UTC). No `LocalDateTime` on an API field or a persisted instant.
- Model a closed set of variants with a sealed type when the set is actually closed. Do not seal types by default.
- Central error handling via `@RestControllerAdvice` and the envelope in `references/19-errors.md`. Framework 404, 405, and 415, and security 401 and 403, keep their own status. They must not fall through to the `Exception` handler.

**HTTP**
- 201 and a `Location` header for POST that creates a resource, 200 for GET, 204 for DELETE.
- 400 validation, 401 unauthenticated, 403 forbidden, 404 missing resource or route, 405 method, 409 conflict, 415 media type, 500 unexpected.

**OpenAPI**
- The file in the project is `src/main/resources/static/openapi.yaml`, generated from the controllers by `references/workflows/generate-openapi.md`.
- Annotations are a valid input to that generation when the project already uses them.
- One document. Do not invent operations. The springdoc major comes from the matrix.

**Logging**
- Log the business outcome, the handled failure, and the unexpected error. Do not log per item in a loop or on every method entry.
- No PII and no secrets in logs: name, email, phone, document, card, password, token, address. Log an id.
- The trace id is the MDC `traceId` printed by the pattern. Repeat it in the message only when the line leaves the process (HTTP or broker header) and the pattern cannot show it.

**Configuration**
- A new service uses YAML (`application.yml` and `application-{profile}.yml`). If the repository already uses `application.properties` for a profile, edit that file and do not convert it unless the user asks. Do not define the same key in both formats.
- Base configuration holds shared non-secret settings. `security.gateway.token` is `${GATEWAY_TOKEN}` with no default. A local default is allowed only in the dev profile.
- A secret or key is never a literal, never has a default outside dev and test, and never appears in a report. A missing or blank value stops the startup. When you find one in the project, follow `references/workflows/secrets.md`.
- Trace sampling is 1.0 in dev and test, and 0.1 in prod. The base file does not force 1.0.
- On Boot 4, set `spring.jackson.deserialization.fail-on-null-for-primitives: false` only when an existing contract sends JSON null into a primitive. Prefer a wrapper type or Bean Validation over disabling the check for new fields.

**Docker**
- Multi-stage build. The Temurin major matches the Java toolchain. Runtime is a JRE image. Build with `./mvnw` or `./gradlew`, whichever the repo has. Do not hardcode Java 26.

**Tests**
- JUnit Jupiter and Mockito, the versions the Boot parent manages. AssertJ for assertions.
- JaCoCo, on `./mvnw verify` or `./gradlew check`: line coverage at least 80% overall, 90% on services, 70% on controllers, 60% on custom repository queries. Branch coverage at least 70% on domain and service code you add or change. Exclude `*Config`, `*Application`, and `*Filter` from the ratio, and still unit-test `GatewayAuthFilter`.
- Unit and web-slice tests do not need Docker or a network. Repository, broker, and integration tests use Testcontainers when Docker is available. Do not substitute H2, HSQLDB, or an embedded MongoDB and treat it as the production engine.
- When Docker or the network is unavailable, run the unit suite, skip integration and e2e with that reason in the report, and do not lower a coverage claim to hide the skip.
- End-to-end tests cover each critical path once for success and once for failure, through the real HTTP port, with the real database and the broker the service uses. Tag them `e2e` and run them with Failsafe or the Gradle e2e suite, not inside the unit suite.
- Mutation testing with PIT on domain and service packages. New services hold at least 70% mutation score there. On an existing service, do not lower the score of a class you touch.
- Coverage is the floor. A test that only calls a mock is not protection.

**Messaging**
- A call whose caller must learn the business result now stays synchronous, with a timeout, a circuit breaker, and an idempotency key. A card charge is this kind of call.
- Work that can finish later is a message: notification, settlement, refund, compensation. The saga around a charge is asynchronous even when the charge itself is synchronous.
- Publish state and the event through a transactional outbox when both must commit or neither must. Consumers are idempotent (inbox). Delivery is at-least-once. Do not claim exactly-once. RabbitMQ and Kafka do not share ack, offset, or dead-letter semantics (`references/34-messaging.md`).
- Failed messages go to a dead-letter queue or topic. Do not retry a non-idempotent operation. Reprocess only after the defect is fixed, through the inbox.

**Authorship and Git**
- JavaDoc `@author`, README maintainer lines, and commits use Emerson Lima, emersondll@outlook.com.
- When the user asks for a commit, set that identity on this repository only if it is not already set. Never change global git config.
- No `Co-Authored-By` trailer, and no mention of an assistant, in commits, pull requests, code, comments, JavaDoc, or docs.
- Conventional Commits in English: `feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`.
- `./mvnw verify` or `./gradlew check` is green before a commit. Never commit to `main`.

## Script

`scripts/audit_java.py <project-dir>` needs `pip install tree-sitter tree-sitter-java`. It checks the mechanical rules and exits 1 on violations. Run it before a refactor (baseline) and before delivery (clean). It scans `src/test` as well as `src/main`.

## Router

Paths are relative to this skill. Read the workflow file in full when the task matches it. For a long reference, jump with `grep -n "^## "`.

| Task | Read |
|---|---|
| Versions, starters, JaCoCo, SpotBugs, Boot 3 vs Boot 4 | `references/01-versions.md` |
| Unit, slice, integration, e2e, or mutation tests | `references/workflows/run-tests.md` and `references/08-testing.md` |
| Refactor or compliance audit | `references/workflows/refactor.md` and `references/39-refactor-checklist.md` |
| README, JavaDoc, openapi.yaml, runbooks | `references/workflows/write-docs.md` and `references/29-docs.md` |
| Make the API RESTful (resources, verbs, DRY, SOLID, KISS) | `references/workflows/rest.md` and `references/04-architecture.md` |
| Design, resilience, security, delivery choices | `references/workflows/practices.md` |
| Overview and requirement list | `references/00-index.md` |
| One-page rules | `references/02-rules.md` |
| New service, packages, layering, API versioning | `references/04-architecture.md` |
| Hexagonal layout | `references/05-hexagonal.md` |
| Style, null-safety, static analysis | `references/06-quality.md` |
| Records, sealed types, pattern matching, JavaDoc | `references/07-java.md` |
| N+1, caching, pools, JVM | `references/09-performance.md` |
| Logging, metrics, tracing | `references/10-observability.md` |
| OpenTelemetry compose stack | `references/12-otel.md` |
| Dockerfile and Compose | `references/11-docker.md` |
| Sync versus async, timeouts | `references/13-sync-async.md` |
| Circuit breaker | `references/14-circuit-breaker.md` |
| Imports | `references/15-imports.md` |
| Stereotype annotations | `references/16-annotations.md` |
| Generate OpenAPI from the controllers, and apply JavaDoc | `references/workflows/generate-openapi.md`, `references/17-openapi.md`, and `references/07-java.md` |
| Passwords, tokens, keys, or a secret found in the project | `references/workflows/secrets.md` |
| Gateway token, IDOR | `references/18-security.md` |
| Error envelope | `references/19-errors.md` |
| RabbitMQ, saga, outbox, DLQ | `references/20-rabbitmq.md` |
| Pagination | `references/21-pagination.md` |
| MongoDB indexes | `references/22-mongodb.md` |
| JPA indexes and Flyway | `references/23-jpa.md` |
| Profiles | `references/24-profiles.md` |
| Maven `pom.xml` | `references/25-maven.md` |
| Gradle build, catalog, cache, locking, test suites | `references/26-gradle.md` |
| Maven multi-module, Enforcer, reproducible build | `references/27-maven-advanced.md` |
| PostgreSQL, MySQL, Redis, JDBC, Liquibase, locking, deadlocks | `references/33-data.md` |
| Kafka, inbox, ack, outbox relay, ordering, redrive | `references/34-messaging.md` |
| OAuth2, OpenID Connect, JWT, Keycloak, injection | `references/35-identity.md` |
| Failure, recovery, upgrade, and rollout scenarios | `references/36-scenarios.md` |
| WireMock, REST Assured, Pact, ArchUnit, jqwik, load | `references/37-more-tests.md` |
| WebFlux, Batch, Integration, Helm, other CI, pools, GC | `references/38-platform.md` |
| Logging, trace id, `AppConstants` | `references/32-logging.md` |
| Idempotency-Key | `references/28-idempotency.md` |
| Branching and pull requests | `references/30-git.md` |
| CI, Vault, Kubernetes | `references/31-cicd.md` |
| Persona | `references/03-conduct.md` |

## Workflow

1. Detect Java, Boot, database, and Lombok as above. Read `references/01-versions.md` before adding a dependency or a language feature.
2. Select the flow. Generating or refreshing the API document uses `references/workflows/generate-openapi.md`, and JavaDoc is written in that same change. Turning the API into resources uses `references/workflows/rest.md` and then the OpenAPI flow. Tests use `references/workflows/run-tests.md`. An existing code change uses `references/workflows/refactor.md`. Docs use `references/workflows/write-docs.md`. A new service implements the rules, then runs the REST flow, the OpenAPI flow, the test flow, and the documentation flow for what was added.
3. Load the topic files from the router. Any new public type also reads `references/07-java.md` and receives JavaDoc before delivery.
4. Implement the smallest change that satisfies the rules. If a new type would have no caller, do not create it.
5. Self-check: JavaDoc present on every public type and method you touched, OpenAPI file matches the mappings, records, constructor injection, imports, status codes, tests and mutation ratchet, profile secrets, logs free of PII, no new unused type, audit script clean.
6. Report in English: what changed, which references governed it, metrics before and after when they exist, and any rule the project could not meet, with the reason.

## Precedence

Follow an explicit user instruction when it contradicts a rule, and state the deviation in one line. When two references disagree, follow `references/01-versions.md` for versions and the more specific topic file for behavior. `references/workflows/practices.md` does not override a numbered reference. An example that omits JavaDoc or runs past 30 lines is incomplete. The code you deliver includes the JavaDoc and stays inside the limits.
