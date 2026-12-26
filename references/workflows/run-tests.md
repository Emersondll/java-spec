# Unit Test Flow

End-to-end flow to create or extend tests until the JaCoCo gates pass **with tests that actually protect behavior**. Coverage is the floor, not the goal. Rules and examples live in `../08-testing.md`; this file is the procedure.

## Gates (from the spec)

| Layer | Target | Test type |
|---|---|---|
| Services | ≥ 90% | Pure unit, Mockito, no Spring context |
| Controllers | ≥ 70% | MockMvc / web slice |
| Repositories | ≥ 60% (custom queries only) | `@DataMongoTest` or `@DataJpaTest` + Testcontainers |
| Overall | ≥ 80% | `./mvnw verify` or `./gradlew check` fails below this |
| Records, `*Config`, `*Application`, `*Filter` | not required | excluded in JaCoCo |

## Step 0: Baseline

1. Detect the database (Mongo or JPA) from `pom.xml` or `build.gradle(.kts)`. `@SpringBootTest` and slice tests need it running (Testcontainers, or the Docker commands in the quick rules).
2. Run `./mvnw clean verify` and keep the result. If it is already red, report that before writing anything.
3. Rank the work from the JaCoCo CSV, worst first, services before everything else:

```bash
python3 - <<'PY'
import csv
rows = list(csv.DictReader(open("target/site/jacoco/jacoco.csv")))
out = []
for r in rows:
    missed, covered = int(r["LINE_MISSED"]), int(r["LINE_COVERED"])
    total = missed + covered
    if total and missed:
        out.append((missed, 100 * covered / total, r["PACKAGE"], r["CLASS"]))
for missed, pct, pkg, cls in sorted(out, reverse=True)[:25]:
    print(f"{pct:5.1f}%  missed={missed:4d}  {pkg}.{cls}")
PY
```

## Step 1: Understand the unit before testing it

For each target class, read the code and list **behaviors**, not methods:

- every branch (`if`, `switch`, ternary, guard clause) and every thrown exception
- boundaries: null, empty, single element, max size, zero, negative, duplicate
- collaborators and what each one returning empty/throwing should cause
- side effects that must (or must never) happen: save, publish event, call remote

Write the matrix as a comment-free checklist in your head or in the reply; each row becomes one test.

## Step 2: Pick the right test type

- Business logic with collaborators: **unit test** with `@ExtendWith(MockitoExtension.class)`. No Spring.
- HTTP contract, status codes, validation, error envelope: **MockMvc/web slice**; assert against `../19-errors.md` codes.
- Custom queries, indexes, TTL: **repository slice + Testcontainers** when Docker is available. Never an in-memory database that behaves differently from production (H2, HSQLDB, embedded MongoDB).
- No Docker and no network: write the unit and web-slice tests, skip repository, broker, and e2e tests, and say so in the report. Do not claim those gates passed.
- Wiring and profiles: a small number of **`@SpringBootTest` + `@ActiveProfiles("test")`** tests. Without Docker, do not start that context if it requires a real database.
- Spring Boot 4 split the test auto-configuration into modules and moved packages. Copy annotations and imports from `../08-testing.md` and the project's existing tests, not from Boot 3 snippets. Prefer `@MockitoBean` over the deprecated `@MockBean` when a Spring context is required.

## Step 3: Write the tests

Conventions:
- Name: `should[Behavior]When[Condition]` (e.g. `shouldThrowExceptionWhenEmailExists`).
- Structure: Arrange / Act / Assert (Given / When / Then), one behavior per test, blank lines between the three blocks.
- Assertions: AssertJ (`assertThat`, `assertThatThrownBy`) over raw JUnit asserts, for readable failures.
- Group with `@Nested` per method or scenario; use `@ParameterizedTest` (`@CsvSource`, `@MethodSource`) for the same logic over many inputs.
- Verify interactions only when the interaction *is* the behavior (event published, repository saved). Use `ArgumentCaptor` to assert what was passed; avoid `verifyNoMoreInteractions` as a reflex.
- Test data: builders or object-mother helpers in `src/test`, not copy-pasted constructors. Records make this cheap.
- Time: inject `Clock` and use `Instant`; never `LocalDateTime.now()` in production code or assertions.
- Async: use Awaitility, never `Thread.sleep`.
- Isolation: each test owns its data. Clean the database in `@BeforeEach` (spec rule) rather than relying on `@Transactional` rollback.
- No `@Disabled`, no `System.out`, no logic (`if`/loops) inside a test body.

Skeleton:

```java
@ExtendWith(MockitoExtension.class)
class UserServiceTest {

    @Mock private UserRepository userRepository;
    @InjectMocks private UserService userService;

    @Nested
    class Create {
        @Test
        void shouldThrowExceptionWhenEmailExists() {
            var request = UserFixtures.createRequest();
            when(userRepository.existsByEmail(request.email())).thenReturn(true);

            assertThatThrownBy(() -> userService.create(request))
                .isInstanceOf(ConflictException.class);

            verify(userRepository, never()).save(any());
        }
    }
}
```

## Step 4: Run, measure, iterate

1. Run only the new class first: `./mvnw -q test -Dtest=UserServiceTest`. Fix until green.
2. Run `./mvnw clean verify`. Open `target/site/jacoco/index.html` or re-run the ranking script.
3. Look at **missed branches**, not just lines. A line can be covered while the `else` is not.
4. Add tests for the remaining behaviors from the Step 1 matrix. Stop when gates pass **and** the matrix is complete; do not add assert-free tests to push a number.
5. If a branch is unreachable, that is a design smell: remove the dead code or simplify it rather than excluding it from coverage.

## Step 5: Verify test quality

- Break something on purpose (flip a condition, remove a `save` call) in the class under test; at least one test must fail. If none does, the tests are decoration.
- For critical services, run PIT on the domain and service packages. A new service holds at least 70% mutation score. On an existing service, the classes you change must not lose mutation score. Use the PIT plugin that matches the JUnit generation in `../01-versions.md`.
- Add or extend an `e2e` test when the change alters a critical path: real HTTP port, Testcontainers for the database and RabbitMQ, one success and one failure. Failsafe runs that tag. MockMvc does not count as e2e.
- Run the suite twice, and once with a random order if the project supports it, to catch order dependence and flakiness. A flaky test is a defect: fix or delete it, never retry-until-green.
- Keep unit tests fast (a service test class should run in well under a second). Slow tests belong in the integration tier.

## Anti-patterns (reject in review)

- Testing getters/setters, records, or Spring wiring for coverage
- Asserting only that mocks were called, with no state or output assertion
- Mocking the class under test, or mocking value objects and records
- Sharing mutable state between tests; static test fixtures that mutate
- Tests coupled to implementation details so that every refactor breaks them
- Catching an exception inside the test instead of asserting it
- Ignoring the error envelope: HTTP tests must assert the standard `code` values

## Delivery checklist

- [ ] Baseline and final coverage reported per layer
- [ ] Services at least 90% line, controllers at least 70%, overall at least 80%, branch at least 70% on the domain and service code you changed, `./mvnw verify` or `./gradlew check` green
- [ ] Critical paths touched by this change have an e2e success and an e2e failure, or an explicit reason they do not
- [ ] Mutation score on changed domain and service classes did not drop. New services are at or above 70%
- [ ] Names follow `should[Behavior]When[Condition]`
- [ ] No `@Disabled`, no sleeps, no flaky tests
- [ ] Error paths and boundaries covered, not only the happy path
- [ ] Commit(s) use `test:` prefix, authored by Emerson Lima, no co-author trailers
