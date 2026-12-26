# Tests beyond the pyramid

`08-testing.md` and `workflows/run-tests.md` are the required pyramid: JUnit Jupiter, Mockito, AssertJ, slices, Testcontainers, e2e, JaCoCo, PIT. This file is the additional tools. Add one only when the task needs it or the project already uses it. Do not add every library to a new service.

When Docker or the network is unavailable, follow scenario 29 in `36-scenarios.md`.

## Awaitility

Use Awaitility for a condition that becomes true after an async handoff: the relay published a row, a consumer applied an inbox row, a cache expired. Bound the wait. Do not `Thread.sleep`.

## WireMock

Use WireMock for an HTTP dependency the service calls. Stub the success, the timeout, and a 500. The test asserts the status the service returns (including 503) and that the timeout is the configured one. Do not call the real partner from a test.

## REST Assured

Use REST Assured for an API test that goes through the real port when MockMvc is not what the project already uses. Assert the status, the problem-json content type, and the `code`. Do not assert a stack trace. If the project tests HTTP with MockMvc, keep MockMvc.

## Pact and Spring Cloud Contract

Use a consumer-driven contract when two services in this system share an API or an event and the user asks to lock that boundary, or the project already has Pact or Spring Cloud Contract. The contract states the request, the status, and the fields the consumer reads. A breaking change fails the contract test before deploy. Do not generate a contract for an endpoint with no consumer.

## ArchUnit

Use ArchUnit when the user asks to lock layering, or the project already has it. The rules that match this spec: no field injection, services do not depend on controllers, domain types do not depend on Spring Data unless the project is already layered that way and the domain module is separate. Do not add a rule the current layout would fail and then ignore the failure.

## jqwik

Use jqwik for a pure function with a wide input space: money rounding, a parser, a state transition. State the property ("any valid request maps to a 400 or a 201", not "it works"). A property test does not replace the example tests for the error codes.

## Security tests

- Gateway filter: missing token 401, wrong token 401, right token passes, and a blank configured token stops the startup (`18-security.md`).
- IDOR: another caller's id returns 403.
- Resource server, when `35-identity.md` applies: bad signature 401, wrong audience 401, missing role 403.
- A test does not print the token.

## Messaging tests

Testcontainers for the broker the service uses. Cover the cases at the end of `34-messaging.md`. Tag broker tests so they do not run in the unit task.

## Concurrency tests

Two threads, one row, opposite versions: one 200 and one 409. A deadlock test, if written, asserts the retry or the stable lock order. Bound the wait with Awaitility. Do not leave a sleep as the assertion.

## Load tests

A load test is not part of `./mvnw verify`. Add it when the user asks to measure a path, with a tool the project already has, or with a documented command the user names. Record the path, the concurrency, and the limit that fails. Do not check in a test that needs a production-sized machine to pass the gate.

## Resilience tests

With WireMock or a stopped container: the timeout fires, the breaker opens after the threshold in `14-circuit-breaker.md`, and the fallback or 503 is what the handler returns. Restore the dependency and show the breaker closes. Do not assert on a private field of the breaker if the HTTP status already proves it.

## What stays out of the unit suite

Testcontainers, e2e, Pact against a broker, and load tests do not run inside the Surefire unit task or the Gradle `test` task. They have their own task. Coverage from a skipped task is not claimed.
