# Engineering Best Practices (market-aligned)

Industry practices that complement the spec. **Precedence:** a rule in the numbered spec files always wins over anything here. Where a market practice differs from the spec (marked "Spec wins"), follow the spec and mention the alternative only if asked. Items are tagged **MUST** (already mandated elsewhere in the spec), **SHOULD** (apply by default), or **CONSIDER** (apply when the context justifies the cost).

## 1. Design and code
- **MUST**, when the task is to make the service RESTful or to restructure its HTTP layer, follow `rest.md`. Apply SOLID, KISS, YAGNI, and DRY as that flow defines them. Prefer composition over inheritance and a class with one reason to change. Do not add a layer the project does not already use.
- **SHOULD** keep objects immutable by default (records, `final` fields); model closed sets of variants with sealed types and exhaustive `switch`; make illegal states unrepresentable.
- **SHOULD** use `Optional` only as a return type (not as a field or parameter); return empty collections, never `null`.
- **SHOULD** use `BigDecimal` (or a money type) for currency, `Instant` for timestamps (**MUST**, spec), UTC internally.
- **SHOULD** write intention-revealing names; comments explain *why*; delete dead code instead of commenting it out.
- **SHOULD** use a domain exception hierarchy mapped centrally to the error envelope; never swallow exceptions, never log-and-rethrow the same exception at multiple layers.
- **SHOULD** use parameterized logging (`log.info("order {} created", id)`), never `System.out`, never log secrets or personal data.
- **CONSIDER** DDD tactical patterns (aggregates, value objects, domain events) only where the domain complexity warrants them; do not impose them on CRUD services.
- **CONSIDER** ArchUnit tests to enforce layering and "no field injection" so the architecture cannot silently erode.

## 2. API design
- **MUST** use resource-oriented URLs, plural nouns, the HTTP method as the verb, and the status codes in `rest.md`. Version in the path as `../04-architecture.md` defines. Hypermedia is optional.
- **MUST** use idempotency keys for mutations (`../28-idempotency.md`) and the pagination contract (`../21-pagination.md`).
- **SHOULD** validate all input at the boundary with Bean Validation; reject unknown or oversized payloads; set request size limits.
- **SHOULD** make changes backward compatible (add fields, do not rename or remove); deprecate before removing.
- Error format: **MUST** use the `ErrorResponse` record in `../19-errors.md`, which is an RFC 9457 Problem Details document (`application/problem+json`) plus the `code`, `timestamp`, and `traceId` extensions. Do not add a second error body.
- **CONSIDER** consumer-driven contract tests (Spring Cloud Contract or Pact) at service boundaries to catch breaking changes before deploy.

## 3. Data
- **MUST** use one schema tool. A new JPA service uses Flyway (`../23-jpa.md`). A service that already uses Liquibase stays on Liquibase (`../33-data.md`). MongoDB uses Mongock (`../22-mongodb.md`). Never auto-DDL in production. Do not run Flyway and Liquibase on the same database.
- **SHOULD** fix N+1 with fetch joins, entity graphs, projections or batch loading; paginate every list; select only needed fields.
- **SHOULD** use optimistic locking (`@Version`) for concurrent updates; keep transactions short and at the service layer; no remote calls inside a transaction.
- **SHOULD** make schema changes expand-then-contract (add, migrate, switch, remove) so deploys and rollbacks stay safe.
- **SHOULD** use the **transactional outbox** pattern when a state change and an event must be atomic, instead of "save then publish" (dual write). Consumers must be idempotent (**MUST**, `../20-rabbitmq.md`).
- Database per service (**MUST**); never share tables across services.

## 4. Resilience
- **SHOULD** set explicit timeouts on every outbound call (connect and read); there is no safe default of "wait forever".
- **SHOULD** retry only idempotent operations, with exponential backoff and jitter and a hard cap; combine with circuit breaker and bulkhead (`../14-circuit-breaker.md`); define a meaningful fallback or fail fast.
- **SHOULD** enable graceful shutdown (`server.shutdown: graceful`) and separate liveness from readiness probes; readiness must reflect dependency health.
- **SHOULD** apply rate limiting at the gateway for public endpoints and backpressure on queue consumers (prefetch limits, DLQ with alerting).
- **CONSIDER** load and chaos tests for critical flows before launch.

## 5. Security
- **MUST** follow `../18-security.md` (trust boundary, `GatewayAuthFilter`, IDOR checks on every resource access).
- **SHOULD** treat the OWASP Top 10 and ASVS as the review baseline: injection, broken access control, cryptographic failures, security misconfiguration, vulnerable components, SSRF, logging failures.
- **SHOULD** apply least privilege everywhere (DB users, service accounts, IAM, Kubernetes RBAC); deny by default.
- **SHOULD** keep secrets out of code, images and git history; inject at runtime (`../31-cicd.md`); rotate regularly.
- **SHOULD** scan dependencies and images in CI (OWASP Dependency-Check or equivalent, Trivy per `../31-cicd.md`), generate an SBOM (CycloneDX), and keep dependencies current with automated PRs.
- **SHOULD** run containers as non-root with a read-only filesystem where possible; pin base images by version (never `latest`).
- **SHOULD** never expose entities or internal errors to clients. Logs carry an id, not PII or a token (`../32-logging.md`).

## 6. Observability and operations
- **MUST** follow `../10-observability.md` and `../12-otel.md` (OpenTelemetry, Micrometer, Prometheus, Loki, Tempo, Grafana).
- **SHOULD** instrument the golden signals (latency, traffic, errors, saturation) and RED/USE per service; propagate trace and correlation IDs in logs and events.
- **SHOULD** define SLOs and alert on symptoms (error budget burn, latency SLO) rather than on every resource spike; every alert links to a runbook (`../29-docs.md`).
- **SHOULD** avoid high-cardinality metric tags (user IDs, request IDs); use traces and logs for those.
- **SHOULD** structure logs (JSON) with level, service, trace ID and event name.

## 7. Performance
- **SHOULD** measure before optimizing (profiler, JFR, load test with a realistic dataset); fix the proven bottleneck.
- **SHOULD** cache read-heavy, slow-changing data with explicit TTL and an invalidation story; never cache without bounds.
- **SHOULD** size connection pools deliberately and set `-XX:MaxRAMPercentage` for containers instead of a fixed `-Xmx`.
- **CONSIDER** virtual threads (`spring.threads.virtual.enabled=true`) for blocking-IO-heavy services; validate with a load test, avoid pooling virtual threads, and bound concurrency to protect downstream systems.

## 8. Testing
- **MUST** meet the gates in `../08-testing.md` and follow `run-tests.md`: line coverage, branch coverage on the change, Testcontainers, a small e2e set on critical paths, and PIT at 70% mutation score for new domain and service code. On legacy code, do not lower the mutation score of a class you touch.
- **SHOULD** keep the pyramid: many fast unit tests, fewer slice/integration tests with real databases (Testcontainers), very few end-to-end tests.
- **SHOULD** make tests FIRST: fast, isolated, repeatable, self-validating, timely. Inject `Clock`; no sleeps; no shared state.
- **SHOULD** use mutation testing (PIT) on domain services as a ratchet, and property-based tests (jqwik) for parsers and calculations. The 70% mutation floor for new services is in `../08-testing.md`.

## 9. Build, delivery and collaboration
- **MUST** use the repository wrapper (`./mvnw` or `./gradlew`), the BOM-managed versions (`../25-maven.md` or `../26-gradle.md`), Conventional Commits and branch/PR flow (`../30-git.md`); never push to `main`.
- **SHOULD** keep the pipeline fast and strict: compile, unit tests, static analysis, integration tests, security scan, image build, deploy; fail on gate violations; no manual steps.
- **SHOULD** keep branches short-lived and PRs small (reviewable in minutes); one logical change per PR; self-review the diff before requesting review.
- **SHOULD** use semantic versioning and immutable, traceable artifacts (image tagged by version and commit SHA); deploy through GitOps (`../31-cicd.md`); make rollback a one-step action.
- **SHOULD** decouple deploy from release with feature flags for risky changes; remove flags once rolled out.
- **SHOULD** track delivery health with the DORA metrics (deployment frequency, lead time, change failure rate, time to restore).
- **SHOULD** run blameless post-incident reviews and convert findings into runbook, test or alert improvements.

## 10. Twelve-factor alignment
Config in environment (via `application.yml` placeholders), stateless processes, backing services as attached resources, logs as event streams to stdout, fast startup and graceful shutdown, dev/prod parity (same database engine in tests via Testcontainers), one codebase per service, admin tasks as one-off jobs.

## 11. Code review checklist (what a reviewer verifies)
- Behavior matches the ticket; edge cases and failure modes handled
- Tests assert behavior and cover error paths; gates green
- No spec violations: records, JavaDoc, constructor injection, imports, status codes, `openapi.yaml` updated
- No secrets, PII in logs, unbounded queries, N+1, or missing timeouts
- Backward compatibility of API, events and schema
- Docs updated (`docs:` changes in the same PR)
- Commit history clean, Conventional Commits, no co-author trailers
