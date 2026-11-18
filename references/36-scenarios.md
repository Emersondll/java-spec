# Failure, change, and recovery scenarios

Each scenario says what to do, how failure is handled, and which test proves it. Load the topic file the scenario names. Do not add a component the scenario does not use.

The report states which scenario applied and any gate that could not be run.

## 1. New Spring Boot service

No build file yet. Maven Wrapper, Java 25, current Boot 4, from `01-versions.md`, unless the user named another version. YAML profiles. Layered layout from `04-architecture.md`. Then `workflows/rest.md`, `workflows/generate-openapi.md`, `workflows/run-tests.md`, and `workflows/write-docs.md` for what was added. One database, chosen by the user or left unconfigured until they choose. Do not add Kafka, Keycloak, Redis, and a broker "to be complete".

## 2. Existing service

Read the build, the Java toolchain, the profiles, and the Lombok usage. Stay on them. Change only what the task names.

## 3. Legacy service

`workflows/refactor.md`. Characterization tests before the structure change. Do not upgrade Java or Boot in the same change as a behavior-preserving refactor.

## 4. Multi-module

`27-maven-advanced.md` or the multi-project section of `26-gradle.md`. One database per deployable module.

## 5. Maven

`25-maven.md`. Gate is `./mvnw verify`.

## 6. Gradle Groovy

`26-gradle.md`. Edit `build.gradle` and `settings.gradle`. Do not add Kotlin DSL files.

## 7. Gradle Kotlin

`26-gradle.md`. Edit `build.gradle.kts` and `settings.gradle.kts`.

## 8. Migrate Maven to Gradle

Only when the user asks. Inventory plugins, dependencies, and profiles. Write the Gradle DSL the user asked for, with the same dependencies and the same Java level. Commit the wrapper. `./gradlew check` must pass. Delete `pom.xml` in the same change only after that pass. Do not migrate as part of a feature.

## 9. Upgrade Java

Only when the user asks. Set the toolchain, `java.version`, JaCoCo, and SpotBugs to the floors in the matrix for the new major. Match the Docker major. Use no language feature the new level does not have, and do not keep a feature the old code used if it was removed. Run `verify` or `check`. Fix compile errors. Do not change behavior.

## 10. Upgrade Spring Boot

Only when the user asks. Stay on Boot 3 or move to Boot 4 as asked, not as a surprise. Follow the matrix: web starter name, Jackson, `@MockBean` versus `@MockitoBean`, Testcontainers, springdoc, Resilience4j artifact, Cloud train. One major line per change. Run the tests. A property rename is a behavior risk: read the Boot release notes for that line and update the profiles.

## 11. Database migration

`33-data.md`. Expand, then contract. Backup before a destructive step. Test the migration against Testcontainers of the same engine. The previous image must still start on the expanded schema.

## 12. New external service

A client with connect and read timeouts, a circuit breaker (`14-circuit-breaker.md`), and an idempotency key if the call mutates. No call inside a database transaction. Map failures to 503 `DEPENDENCY_UNAVAILABLE`. Test with WireMock (`37-more-tests.md`): success, timeout, and 500.

## 13. Add messaging

If the service has no broker and the user asks, RabbitMQ follows `20-rabbitmq.md` and `34-messaging.md`. Kafka follows `34-messaging.md` only. Do not add both.

## 14. Database down

Readiness fails. In-flight transaction rolls back. The caller gets 503. The outbox row is not marked published. Liveness stays up if the process is up. Test by stopping the container or refusing the connection. Do not catch the error and return an empty success.

## 15. RabbitMQ down

The relay leaves `published_at` null and retries. Publisher confirms that fail are logged with the event id. Consumers do not ack. Test with the broker stopped and then started: the unpublished row is sent once, and the inbox prevents a double apply.

## 16. Another microservice is unreachable

Timeout fires. The breaker opens. Fallback is a defined behavior or a 503, not a made-up payload. `traceId` is on the outbound header. Test the timeout and the open breaker.

## 17. Duplicate message

The inbox unique key rejects the second insert. The handler acks and does not apply again. Test by delivering the same event id twice.

## 18. Event out of order

The consumer compares the monotonic version and ignores an older one (`34-messaging.md`). Test with version 2 applied before version 1: the stored state stays at 2.

## 19. Transaction failure

The exception leaves the `@Transactional` method. The database rolls back, including the outbox insert. The caller sees the error from `19-errors.md`. Test that a thrown exception leaves no row.

## 20. Deadlock

`33-data.md`. Stable lock order, short transaction, bounded retry of the whole transaction, then 503. Test the retry. Do not ship the lock-order bug.

## 21. Concurrent update

`@Version` or the document version. The loser gets 409 `CONFLICT`. Test two updates of the same version: one commits, one conflicts.

## 22. Authentication failure

Missing or invalid credential: 401 `UNAUTHORIZED`. The token is not in the log. Test the filter or the resource server with a missing header and a bad signature.

## 23. Authorization failure

Authenticated caller, wrong owner or role: 403 `FORBIDDEN`. The IDOR test from `18-security.md` uses another caller's id and expects 403.

## 24. Slow service

`09-performance.md`. Look at the query, the pool, and N+1 before adding cache or instances. Explain the query on the engine the service uses. A list is paginated.

## 25. Memory

Do not raise the heap as the first change. Look for a static collection that grows, a `ThreadLocal` that is not removed, an HTTP client that is not closed, and a cache with no TTL (`33-data.md`, Redis). Actuator heap dumps are protected as `18-security.md` protects actuator. Container heap uses `MaxRAMPercentage` from `11-docker.md`. Do not tune the collector unless the user asks (`38-platform.md`).

## 26. Production failure

Read the trace id, the status, and the health indicators. Do not restart as the only step. Capture the error code and the dependency that failed. A 500 with `INTERNAL_ERROR` is a defect to trace, not a reason to log the body of the request.

## 27. Roll back a deploy

Redeploy the previous image. That image must start on the current schema, which is why migrations expand first (`33-data.md`). Helm rollback is in `38-platform.md` when Helm is the deployer. A migration that already dropped a column cannot be undone by an image rollback. Fix forward.

## 28. Recovery after an outage

Database and broker return. Readiness goes up. The relay publishes unpublished outbox rows. Consumers drain the queue. The inbox skips duplicates. Do not flush the DLQ until the poison cause is fixed (scenario 35).

## 29. Tests without external infrastructure

Unit and web-slice tests. No Testcontainers and no H2 standing in for PostgreSQL. The report says integration and e2e were not run. Coverage numbers are the unit numbers, labeled as such.

## 30. No internet

Use the committed wrapper and the local cache. Do not add a dependency that is not already cached or vendored. Do not download a new plugin to satisfy a style preference. If a required artifact is missing, stop and say which coordinate is missing.

## 31. Vulnerable dependency

Run the scanner the pipeline already has (Trivy in `31-cicd.md`, or OWASP dependency-check if it is already configured). Bump through the Boot BOM or a constraint that names the CVE (`26-gradle.md` or `27-maven-advanced.md`). Run the tests. Do not suppress a finding to go green without a comment that names the reason and a review date.

## 32. Refactor without changing behavior

`workflows/refactor.md`. Existing tests stay green. The OpenAPI file does not change unless a mapping changed, and a mapping change is not this scenario.

## 33. A change across services

Change the contract first, in a compatible way (scenario 34). Deploy consumers that accept the new field before producers send it. Do not require two services to deploy in the same minute. Each service keeps its own database.

## 34. Breaking API or event

Add a field or a new path version. Do not rename or remove a field in the same release callers still use. Events increment `eventVersion` and keep the previous consumer until producers have moved (`34-messaging.md`). A contract test (`37-more-tests.md`) covers the boundary when the project has one. The OpenAPI file changes in the same commit as the mapping.

## 35. Reprocess messages

`34-messaging.md`. Fix the handler, republish from the DLQ or DLT with the same event id, let the inbox apply once. Do not requeue a payload that will fail the same way.
