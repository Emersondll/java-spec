# Logging and shared constants

Logs exist to operate the service. A line that does not help a later incident does not get written. Shared messages and shared data values live in one utility class so call sites do not invent their own wording.

## What to log

| Level | When | Example |
|---|---|---|
| INFO | One business outcome | Order created, payment accepted, message published |
| WARN | A handled failure the caller can retry or that used a fallback | Timeout, circuit open, duplicate idempotency key |
| ERROR | An unexpected failure, once, with the exception as the last argument | Persistence failure after the outbox write |
| DEBUG | A fact you need only while diagnosing, off in production | Branch taken, payload size |

Do not log method entry and exit. Do not log inside a loop once per item. Do not log the same fact at INFO and again at DEBUG. Do not log a success and then log the object you just saved.

## PII and secrets

A log line does not contain personal or secret data. That includes name, email, phone, tax id, card number, account number, password, token, `Authorization` header, session id, full address, and date of birth.

Log an opaque identifier: user id, order id, message id, status, error code, duration. When the only input is an email, log that the lookup happened, not the address.

```java
log.info(AppConstants.Messages.USER_LOOKUP, userId);
log.error(AppConstants.Messages.PERSISTENCE_FAILED, orderId, ex);
```

Do not pass the exception message to the client. The error envelope stays generic (`19-errors.md`).

## Trace id

Micrometer puts `traceId` in the MDC. The log pattern prints `%X{traceId}` once per line. Do not also append the trace id to the message.

Use the trace id on purpose when the pattern cannot show it:

- a header on an outbound HTTP call
- a header or message property on RabbitMQ
- a field in the error envelope when `19-errors.md` already includes it

Do not generate a second correlation id beside the trace id. Sampling stays 1.0 in dev and test, and 0.1 in prod (`24-profiles.md`).

## AppConstants

Create `common/util/AppConstants` only when at least two types share a message or a data value. One use stays `private static final` on that type. Do not add the class empty.

- `Messages` — text shown to a caller or passed to an exception or a log template. Placeholders use `{}` for SLF4J. Do not concatenate a personal value into the template.
- `Data` — limits, paths, header names, queue names, and other values used by more than one class.

A literal used once, inside one method, stays a `private static final` on that type. A value used by two types moves into `AppConstants`.

```java
/**
 * Shared messages and shared data values.
 *
 * @author Emerson Lima
 */
public final class AppConstants {

    private AppConstants() {
    }

    /**
     * Log templates and client-facing messages.
     */
    public static final class Messages {

        /** Lookup completed. The argument is the user id, never the email. */
        public static final String USER_LOOKUP = "User lookup completed, userId={}";

        /** Persistence failed. Arguments are the entity id and the exception. */
        public static final String PERSISTENCE_FAILED = "Persistence failed, entityId={}";

        public static final String USER_NOT_FOUND = "User not found";

        private Messages() {
        }
    }

    /**
     * Values shared across types: limits, paths, header names.
     */
    public static final class Data {

        public static final int DEFAULT_PAGE_SIZE = 20;
        public static final int MAX_PAGE_SIZE = 100;
        public static final String API_V1 = "/api/v1";
        public static final String TRACE_HEADER = "traceparent";

        private Data() {
        }
    }
}
```

Do not put secrets, environment-specific URLs, or entity field values in this class. Those belong in `application.yml` or in the request.
