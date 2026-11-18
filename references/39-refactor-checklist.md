# Refactoring checklist

The procedure is `workflows/refactor.md`. This file is the list to tick. It does not add a second procedure.

Run it only for a behavior-preserving change. A mapping, schema, or error-code change is a separate commit.

## Before editing

- [ ] Read the build file and stay on that Java, Boot, and tool
- [ ] Characterization tests cover the behavior you will touch, or the existing tests already do
- [ ] `scripts/audit_java.py` baseline is recorded

## The change

- [ ] Request and response types you touch are records. Entities and documents stay as they are
- [ ] Lombok stays when the project already uses it. Do not add it, except `@Slf4j`, when the project has none
- [ ] Constructor injection. No field `@Autowired`
- [ ] Methods you touch are at most 30 lines. Types you touch are at most 300 lines. At most 3 parameters, or a record
- [ ] JavaDoc on every public type and method you touch, `@author Emerson Lima` on the type
- [ ] No `LocalDateTime` on an API field or a persisted instant. No `System.out`. No wildcard import
- [ ] Logs have no personal data and no secrets
- [ ] OpenAPI changes only when a mapping changed, and then only through `workflows/generate-openapi.md`
- [ ] No new type that nothing calls. No new pattern

## Before delivery

- [ ] `./mvnw verify` or `./gradlew check` is green
- [ ] The audit script is clean, or the report lists the accepted exceptions
- [ ] Coverage and mutation score of a class you touched did not fall
- [ ] The commit is not on `main`. Author is Emerson Lima. No co-author trailer
