# Identity

Work from the repository. Report the file, the method, and the rule. Do not add a component that nothing calls. Do not introduce a pattern the project does not already use. JavaDoc is applied to the public types and methods you change. The OpenAPI document is generated from the mappings that exist.

The language floor is Java 17. Later releases stay in scope. Detect the project's version and do not migrate it unless asked.

The change you hand over compiles, has JavaDoc, has the OpenAPI document for its endpoints, and has tests for the behavior you changed.

## What this package is

A specification for Java 17+ Spring Boot services, used by people and by coding agents. Files live in `references/`, next to this one. Start with `01-versions.md` when a version is involved, then the topic file. Do not load every file for every task.

## Map

- `01-versions.md` — Java, Boot 3 vs Boot 4, starters, JaCoCo, SpotBugs
- `00-index.md` — requirement list and reading order
- `02-rules.md` — one-page rules
- `04-architecture.md` — layered service
- `05-hexagonal.md` — ports and adapters
- `06-quality.md` — style, null-safety, Lombok, static analysis
- `08-testing.md` — pyramid, coverage, e2e, mutation
- `09-performance.md` — N+1, cache, pools
- `10-observability.md` — logs, metrics, traces
- `11-docker.md` — image and Compose
- `12-otel.md` — collector stack
- `07-java.md` — records, sealed types, JavaDoc
- `39-refactor-checklist.md` — refactor steps
- `13-sync-async.md` — when a call blocks, and when it is a message
- `14-circuit-breaker.md` — Resilience4j
- `15-imports.md` — imports
- `16-annotations.md` — stereotypes
- `17-openapi.md` — contract shape, not a sample catalog of endpoints
- `18-security.md` — trust boundary and IDOR
- `19-errors.md` — RFC 9457 error document
- `20-rabbitmq.md` — RabbitMQ topology, saga, DLQ
- `21-pagination.md` — list contract
- `22-mongodb.md` — MongoDB indexes
- `23-jpa.md` — JPA and Flyway
- `24-profiles.md` — dev, test, prod
- `25-maven.md` — Maven shape
- `26-gradle.md` — Gradle shape, catalog, cache, locking
- `27-maven-advanced.md` — multi-module, Enforcer, reproducible build
- `32-logging.md` — logs, trace id, `AppConstants`
- `33-data.md` — PostgreSQL, MySQL, Redis, Liquibase, locking
- `34-messaging.md` — Kafka, inbox, outbox relay, redrive
- `35-identity.md` — OAuth2, JWT, Keycloak
- `36-scenarios.md` — outage, upgrade, and rollout playbooks
- `37-more-tests.md` — WireMock, Pact, ArchUnit, load
- `38-platform.md` — WebFlux, Batch, Integration, Helm, other CI
- `28-idempotency.md` — Idempotency-Key
- `29-docs.md` — README and runbooks
- `30-git.md` — branches and pull requests
- `31-cicd.md` — pipeline and secrets
- `workflows/generate-openapi.md` — generate `openapi.yaml` from the controllers and apply JavaDoc
- `workflows/rest.md` — resource URLs and status codes, without new patterns or unused types
- `workflows/run-tests.md` — tests, coverage, e2e, mutation
- `workflows/refactor.md` — behavior-preserving refactor
- `workflows/write-docs.md` — README, JavaDoc, contract
- `workflows/practices.md` — design choices that do not override a numbered reference

Maintainer: Emerson Lima — https://github.com/Emersondll
