# Documentation Flow

Procedure to create or update documentation for a microservice. Authoritative rules are in `../29-docs.md` (structure, AI rules, boundaries) and `../17-openapi.md` (API contract). This file sequences the work across all documentation layers.

## Golden rules

- **Document only what exists.** Read the code. Never invent endpoints, components, variables, integrations, or business rules.
- **One API document.** Generate or update it with `generate-openapi.md`. Do not keep a second contract for the same operation.
- **JavaDoc is applied** on every public type and method you add or change, in the same change as the code.
- **English only**, professional tone, no emoji in headings, relative links inside the repo.
- **Update, do not overwrite.** Preserve hand-written content that is still accurate.
- Stale documentation is a defect with the same urgency as a bug.

## The four documentation layers

| Layer | Where | Written when |
|---|---|---|
| Code docs (JavaDoc) | In source | With every new or changed public class, method, record, field |
| API contract | `src/main/resources/static/openapi.yaml` | With every endpoint, schema or error change |
| Project docs | `README.md` (≤ 200 lines) and `src/main/resources/docs/*.md` (each < 300 lines) | With changes to architecture, config, events, deployment |
| Decisions | Optional `src/main/resources/docs/adr/` (an extension to the spec tree; add it only with the owner's agreement) | When a significant, hard-to-reverse choice is made |

## Flow

### 1. Pre-generation (read-only)
1. Read `../29-docs.md` sections 1 to 5 and the spec files you will link to.
2. Inventory the code: controllers and routes, services, entities, events published and consumed (exchanges, queues, DLQs), config properties and env vars, profiles, Dockerfile/Compose, CI workflows, dependencies in `pom.xml`.
3. Identify service name, domain and boundaries. Check existing docs and decide update vs create per file.

### 2. JavaDoc

Apply it before delivery. A public type or method without it is not done.

- Type: purpose, `@author Emerson Lima`.
- Method: what the method does, `@param`, `@return`, `@throws` for each exception the method can throw.
- Record: the record and every component with `@param`.
- Do not restate the method name. Do not add a type only so it can carry JavaDoc.

Maven: `./mvnw -q javadoc:javadoc`. Gradle: `./gradlew javadoc`. Warnings on the types you touched are failures.

### 3. OpenAPI

Follow `generate-openapi.md`. The document lists the mappings that exist and no others. README files point at `openapi.yaml`. They do not copy the operations.

### 4. Project docs, in this order
Follow the 15-step generation order from `../29-docs.md` section 4.3:
1. `docs/README.md` (index) then root `README.md`
2. `architecture.md`, `context.md`, `configuration.md`, `deployment.md`
3. `observability.md`, `events.md`, `troubleshooting.md`
4. `runbooks/README.md` and `runbooks/incident-template.md`

Root `README.md` sections: Overview, General Architecture (Mermaid), Tech Stack, API Contract (pointer to `openapi.yaml`), Quick Start, Key Configuration, Supplementary Documentation, Maintainer. It must not list endpoints.

Content guidance that makes docs useful (not just compliant):
- **Quick Start** must be copy-paste runnable and tested: prerequisites, build, run dependencies (Compose), run app, a health check call.
- **configuration.md**: one table of env vars with name, purpose, default, required-in-prod, and secret or not. Never include real secret values.
- **events.md**: per event: producer, consumers, routing key, payload record, idempotency key, retry/DLQ behavior.
- **troubleshooting.md**: symptom, likely cause, how to confirm, fix. Link to `../19-errors.md` for error codes.
- **runbooks**: trigger/alert, impact, first-response steps, escalation, rollback. Written for someone paged at night.
- Diagrams: Mermaid only where structure matters (architecture, data flow, SAGA). Keep them small enough to read.

### 5. Validate
Run the validation checklist from `../29-docs.md` section 4.4, and in addition:

```bash
# every relative link resolves
grep -rnoE '\]\((\.{1,2}/|[A-Za-z0-9_-]+\.md)[^)]*\)' README.md src/main/resources/docs | head -50
wc -l README.md src/main/resources/docs/*.md
grep -rnE 'LocalDateTime|@Autowired' README.md src/main/resources/docs
```

- Commands in Quick Start actually work on a clean checkout.
- No stack traces, internal class dumps or sensitive data.
- Documentation changes did not break `./mvnw verify` or `./gradlew check`.

### 6. Deliver
- Commit with `docs:` prefix, e.g. `docs: document order events and DLQ behavior`. Author Emerson Lima, no co-author trailers.
- In the same PR as the code change that required it whenever possible, so code and docs ship together.

## Maintenance triggers

| Code change | Update |
|---|---|
| Endpoint, schema, status or error code | `openapi.yaml` |
| New or changed env var, profile, feature flag | `configuration.md` |
| New component, dependency or boundary | `architecture.md`, `context.md`, README diagram |
| New or changed event | `events.md` |
| Pipeline, image, rollout or rollback change | `deployment.md` |
| New metric, dashboard or alert | `observability.md` |
| New incident type or recurring failure | `troubleshooting.md`, runbook |
