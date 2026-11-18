# Synchronous and asynchronous communication

A call whose caller must learn the business result now is synchronous. Work that can finish later is a message. Do not add `@Async`, a broker, or a client the service does not already use unless the task needs that call.

Related files: `14-circuit-breaker.md` for timeouts and breakers, `20-rabbitmq.md` and `34-messaging.md` for the broker the service already has, `19-errors.md` for the status the caller receives.

## Which side of the call

| The caller needs | Do this |
|---|---|
| The business result now (a charge approved or declined, a lookup the response includes) | Synchronous HTTP. Connect timeout and read timeout. Circuit breaker. Idempotency-Key when the call creates or charges. |
| A later step (notification, settlement, refund, compensation) | A message. The saga around a synchronous charge is asynchronous. |
| A repository read or write | The caller thread. Do not wrap it in `@Async`. No remote call inside the transaction. |
| An audit row that must exist if the business write exists | The same transaction, or the outbox. Not fire-and-forget. |
| Email or another notification | A message or a durable handoff. The HTTP response does not wait for the mail server. Do not log the address. |

A cascade of later steps is a saga (`20-rabbitmq.md`), not a reason to make the charge itself asynchronous.

## Synchronous call

- Set both timeouts. There is no safe default of "wait for the platform".
- On Boot 4 use `RestClient` from `spring-boot-starter-restclient`. On Boot 3, `RestClient` or the `RestTemplate` the project already has. Do not add `RestTemplate` to a Boot 4 service.
- A timeout or an open breaker becomes 503 `DEPENDENCY_UNAVAILABLE` unless the service has a defined fallback that is still true.
- Do not block on a `Future` inside the request thread. That is a synchronous call with extra steps.
- Map the failure in `19-errors.md`. Do not throw `RuntimeException` with the partner's body.

## Asynchronous work

- Publish through the outbox when the database row and the event must commit together (`34-messaging.md`).
- The consumer is idempotent. Delivery is at-least-once.
- An exception in the consumer is logged once, with an id, and the message is retried or dead-lettered. It is not discarded.
- Do not log an email, a name, a token, or the payload when the payload has personal data.

## What not to copy

Timeouts are explicit and come from `14-circuit-breaker.md`. The HTTP client matches the Boot generation in `01-versions.md`.
