# Refactoring Flow

Procedure for bringing existing Java/Spring code into compliance with the spec **without changing behavior**. The per-rule details and before/after examples are in `../39-refactor-checklist.md`; this file is the order of operations plus focused recipes.

## Principles

1. **Behavior is frozen.** A refactor commit changes structure only. A bug found on the way becomes a separate `fix:` commit or a note to the user.
2. **Tests first.** If the flow has weak coverage, write characterization tests (pin down current behavior, including odd behavior) using `run-tests.md` before touching it.
3. **Small, reversible steps.** One concern per commit, build green after each.
4. **Stay in scope.** Refactor the flow requested; list other findings instead of fixing them silently.

## Phase 0: Safety net

- Branch from updated `main`: `refactor/<ticket>-<short-description>` (see `../30-git.md`). Never commit to `main`.
- `./mvnw clean verify` must be green. Record coverage for the touched classes.
- Public contracts are frozen: `openapi.yaml`, event payloads, DB schema, error codes. Changing them is a feature, not a refactor; ask first.

## Phase 1: Audit (read-only)

Run the audit script first, then the quick greps; summarize findings by priority before editing.

```bash
pip install tree-sitter tree-sitter-java   # once
python3 <skill-dir>/scripts/audit_java.py <project-dir>   # exit 1 when violations exist
```

The script checks main and test sources, per file and line: field injection, wildcard imports, `System.out`, `LocalDateTime`, methods over 30 lines, types over 300 lines (the type span, not the file), more than 3 parameters, nesting deeper than 2, missing JavaDoc on public types and methods, missing `@param` on record components, missing `@author Emerson Lima` under `src/main`, DTO classes that are not records, `throw new RuntimeException`, `return null`, TODO without a ticket, `@MockBean`, a profile defined in both `.yml` and `.properties`, a hardcoded secret, a tracked key or `.env` file, and weak cryptography. For the last three, follow `secrets.md`. An existing `application.properties` with no YAML twin is not a violation. The greps below are the fallback when Python is unavailable. They cannot see method length or missing JavaDoc.

```bash
SRC=src/main/java
echo "== field injection";            grep -rnE '@Autowired\s*$|@Autowired\s+(private|protected)' $SRC
echo "== wildcard imports";           grep -rnE '^import .*\*;' $SRC
echo "== System.out / printStackTrace"; grep -rnE 'System\.(out|err)|printStackTrace' $SRC
echo "== LocalDateTime";              grep -rn 'LocalDateTime' $SRC
echo "== TODO/FIXME";                 grep -rnE 'TODO|FIXME' $SRC
echo "== mixed config";              find . \( -name 'application*.properties' -o -name 'application*.yml' \) -not -path './target/*'
echo "== DTO POJOs (Lombok/getters)"; grep -rlE '@(Data|Getter|Setter)' $SRC | grep -iE 'dto|request|response'
echo "== classes > 300 lines";        find $SRC -name '*.java' -exec awk 'END{if(NR>300)print FILENAME": "NR}' {} \;
```

Also check by reading: N+1 patterns (repository calls in loops), missing pagination on list endpoints, business logic in controllers, entities returned from services, duplicated blocks, nullable returns of collections.

### Contract-affecting corrections (separate commit, called out in the PR)

Some spec rules change what clients observe. They are required by the spec, but they are not "behavior preserving", so isolate them in their own commit, list them in the PR description, and ask for approval when the service has external consumers:

- `null` body or 200 on missing resource becomes 404 with the error envelope; creation returns 201 + `Location`; delete returns 204
- generic `RuntimeException` (HTTP 500) becomes `ConflictException` / `ResourceNotFoundException` / validation errors (409 / 404 / 400)
- unversioned paths such as `/users` become `/api/v1/users`
- `LocalDateTime` to `Instant` changes the JSON format of the field (offset-less to `...Z`) and the meaning of stored values; confirm before changing serialized fields
- one DTO used for input and output is split into request and response records, dropping fields clients may still send

Structural refactors (records for internal types, constructor injection, extract method, JavaDoc, imports) stay in their own commits and never need approval.

## Phase 2: Plan

Present a short table (finding, count, priority, planned commit). Priority comes from the spec:

1. **High** (breaking or security risk): DTO POJOs to records, field injection to constructor, missing null checks, N+1.
2. **Medium** (quality): JavaDoc, methods > 30 lines, classes > 300 lines, HTTP status codes.
3. **Low** (optimization): metrics, query tuning, caching, profiling.

## Phase 3: Execute (one recipe per commit)

Verify after **each** recipe: compile, targeted tests, then full `verify` before the PR.

### R1. POJO to record
Trigger: DTO/request/response with `@Data`, getters/setters, or a no-arg constructor.
1. Convert to `record`; move validation to compact constructor or Bean Validation annotations.
2. Update call sites (`getX()` becomes `x()`), mappers and tests.
3. JavaDoc on the record and every component. Entities are not records.

### R2. Field injection to constructor injection
Trigger: `@Autowired` on fields, or `@InjectMocks` tests that depended on field injection.
1. Make dependencies `private final`; add a single constructor (Lombok `@RequiredArgsConstructor` only if the project already uses Lombok on entities).
2. Drop `@Autowired` (a single constructor needs none).
3. Fix tests that set fields reflectively; prefer constructor creation or `@InjectMocks`.
4. If it reveals a circular dependency, stop and report; do not hide it with `@Lazy`.

### R3. Extract method (> 30 lines)
1. Add or confirm tests on the method.
2. Extract cohesive blocks into `private` methods named for intent (`validateStock`, `buildOrderEvent`), each doing one thing at one level of abstraction.
3. Keep parameter count under 3 where practical; introduce a record to group related arguments.
4. Do not change order of side effects or transaction boundaries.

### R4. Guard clauses
Trigger: nested `if/else` deeper than two levels.
1. Invert conditions and return or throw early for invalid or edge cases.
2. Leave the happy path flat at the bottom.
3. Replace `null` returns with `Optional` for single results or an empty collection for lists.

### R5. Lean controller
Trigger: validation rules, mapping loops, repository calls or business conditions inside a controller.
1. Move logic into the service; controller only binds, delegates, and maps status codes.
2. Correct status codes (201 + `Location` on POST, 204 on DELETE, and so on).
3. Errors go through `GlobalExceptionHandler` and the standard envelope.

### R6. DRY extraction
Trigger: duplicated block of more than a few lines in 3+ places, or duplication above 3% in Sonar.
1. Confirm the duplicates are the same *concept*, not coincidentally similar code.
2. Extract to a focused collaborator or utility with a descriptive name; avoid generic `Utils` dumping grounds.
3. Repeated literals become `private static final` constants.

### R7. Documentation and annotations
- JavaDoc on every public type and method you touch, `@param` on every record component, and `@author Emerson Lima` on the type.
- Spring stereotypes per `../16-annotations.md`; explicit imports per `../15-imports.md`.
- One OpenAPI source per operation, generated by `generate-openapi.md`. Do not add a second contract.

### R8. Cleanups
`LocalDateTime` to `Instant`; remove `System.out`; TODO/FIXME without a ticket reference; do not convert `application.properties` to YAML unless the user asks; if both formats define the same profile, keep the one the repository already treats as source and remove the duplicate; entity ID type matches the database (Mongo `String`, JPA `Long`).

## Phase 4: Verify

```bash
python3 <skill-dir>/scripts/audit_java.py <project-dir>   # must exit 0 (or list only accepted exceptions)
./mvnw clean verify          # tests + JaCoCo gates
./mvnw checkstyle:check
./mvnw spotbugs:check
./mvnw javadoc:javadoc       # must finish without warnings
./mvnw sonar:sonar           # only if the project is configured for it
```

Acceptance: zero critical Sonar issues, zero Checkstyle violations, zero critical SpotBugs, JaCoCo gates met, application starts, API behavior unchanged (existing API tests green, `openapi.yaml` untouched unless approved).

## Phase 5: Deliver

- Commits: `refactor(scope): imperative subject` (English, ≤ 72 chars), body explains why. Tests use `test:`, docs `docs:`. Author is Emerson Lima; no co-author trailers; no mention of AI tools.
- Open a PR to `main` with what / why / how, before-and-after metrics, and the list of findings intentionally left out of scope.
- CI green before requesting review.

## When to stop and ask

- The refactor would change an API, event, schema or error code
- Circular dependencies or hidden coupling surface
- Behavior is untested and cannot be characterized safely
- The existing project contradicts the spec in a way that needs a migration decision (Java version, Lombok policy, database choice)
