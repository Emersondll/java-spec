# Index

> **Author:** Emerson Lima — [github.com/Emersondll](https://github.com/Emersondll)

This is the file list. The contract is `../SKILL.md`. Versions are only in `01-versions.md`. When a topic file disagrees with those two, follow them.

## Start here

| File | What it decides |
|---|---|
| `../README.md` | What this package contains and how it is organized |
| `../SKILL.md` | Rules, router, precedence |
| `01-versions.md` | Java, Boot 3 and Boot 4, starters, JaCoCo, SpotBugs, image majors |
| `02-rules.md` | One-page rules |
| `03-conduct.md` | How to work |

## Workflows

| File | What it decides |
|---|---|
| `workflows/generate-openapi.md` | Generate `openapi.yaml` from the controllers. JavaDoc in the same change |
| `workflows/rest.md` | Resource URLs and status codes. No new pattern and no unused type |
| `workflows/run-tests.md` | Unit, slice, integration, e2e, coverage, mutation |
| `workflows/refactor.md` | Behavior-preserving change |
| `workflows/write-docs.md` | README, JavaDoc, runbooks |
| `workflows/secrets.md` | Passwords, tokens, and keys: find, fix, keep, rotate |
| `workflows/practices.md` | Choices that do not override a numbered reference |

## Topics

| File | What it decides |
|---|---|
| `04-architecture.md` | Layered service, packaging, versioning |
| `05-hexagonal.md` | Ports and adapters, only when the project already is hexagonal |
| `06-quality.md` | Style, null-safety, Lombok, static analysis |
| `07-java.md` | Records, sealed types, pattern matching, JavaDoc |
| `08-testing.md` | Pyramid, JaCoCo, Testcontainers, PIT |
| `09-performance.md` | N+1, cache, queries |
| `10-observability.md` | Logs, metrics, traces |
| `11-docker.md` | Image and Compose |
| `12-otel.md` | Collector stack |
| `13-sync-async.md` | When a call blocks and when it is a message |
| `14-circuit-breaker.md` | Resilience4j |
| `15-imports.md` | Import order |
| `16-annotations.md` | Stereotypes |
| `17-openapi.md` | Contract shape. Not a list of endpoints |
| `18-security.md` | Gateway token, IDOR, secrets |
| `19-errors.md` | RFC 9457 `ErrorResponse` |
| `20-rabbitmq.md` | RabbitMQ topology and choreography |
| `21-pagination.md` | List contract |
| `22-mongodb.md` | MongoDB indexes and Mongock |
| `23-jpa.md` | JPA indexes and Flyway |
| `24-profiles.md` | dev, test, prod |
| `25-maven.md` | Single-module POM |
| `26-gradle.md` | Gradle, either DSL |
| `27-maven-advanced.md` | Multi-module, Enforcer, reproducible build |
| `28-idempotency.md` | Idempotency-Key |
| `29-docs.md` | README boundary |
| `30-git.md` | Branches, commits, pull requests |
| `31-cicd.md` | Pipeline and secrets |
| `32-logging.md` | PII, trace id, `AppConstants` |
| `33-data.md` | PostgreSQL, MySQL, Redis, Liquibase, locking, deadlocks |
| `34-messaging.md` | Inbox, ack, outbox relay, Kafka, redrive |
| `35-identity.md` | OAuth2, JWT, Keycloak, injection |
| `36-scenarios.md` | The operational scenarios |
| `37-more-tests.md` | WireMock, Pact, ArchUnit, load |
| `38-platform.md` | WebFlux, Batch, Integration, Helm, other CI, pools |
| `39-refactor-checklist.md` | Tick list for a refactor |

`scripts/audit_java.py` checks the mechanical rules. The `java-spec-engineer` agent applies this skill in any project (`../README.md`).

Maintainer: Emerson Lima — https://github.com/Emersondll
