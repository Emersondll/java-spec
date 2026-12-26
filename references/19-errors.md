# Error Response Standard

> **Author:** Emerson Lima — [github.com/Emersondll](https://github.com/Emersondll)
>
> The HTTP error body is one RFC 9457 Problem Details document. The Java type remains `ErrorResponse`. Do not add a second envelope. `code`, `timestamp`, and `traceId` are extension members. The media type is `application/problem+json`.

---

## 1. Standard Envelope

Every error returned by the API MUST have exactly this JSON body:

```json
{
  "type": "about:blank",
  "title": "Bad Request",
  "status": 400,
  "detail": "email: must not be blank",
  "instance": "/api/v1/users",
  "code": "VALIDATION_ERROR",
  "timestamp": "2026-06-17T10:30:00Z",
  "traceId": "4bf92f3577b34da6a3ce929d0e0e4736"
}
```

| Field | Type | Required | Description |
|---|---|---|---|
| `type` | URI | Yes | Problem type. Use `about:blank` unless the service already publishes a stable problem URI. |
| `title` | String | Yes | HTTP reason phrase for `status`. Same for every response of that status. |
| `status` | int | Yes | Numeric HTTP status code |
| `detail` | String | Yes | What failed, without PII, secrets, SQL, or class names |
| `instance` | URI | Yes | Request URI that failed |
| `code` | String | Yes | Extension. Internal code in SNAKE_UPPER_CASE |
| `timestamp` | ISO 8601 UTC | Yes | Extension. When the handler built the body |
| `traceId` | String | Yes | Extension. MDC `traceId`. Omit the member only when no trace exists; do not invent one |

**Fields FORBIDDEN in the response:**
- Stack traces
- Internal database or framework messages
- Java class or package names
- Sensitive data (passwords, tokens, SSN)

---

## 2. Internal Codes (`code`) by Domain

### Validation
| `code` | Status | Situation |
|---|---|---|
| `VALIDATION_ERROR` | 400 | Bean Validation failed (`@Valid`) |
| `INVALID_FORMAT` | 400 | Wrong type or format (e.g., invalid date) |
| `MISSING_REQUIRED_FIELD` | 400 | Required field is absent |

### Authentication / Authorization
| `code` | Status | Situation |
|---|---|---|
| `UNAUTHORIZED` | 401 | Token missing or invalid |
| `FORBIDDEN` | 403 | Valid token but insufficient permission (includes IDOR) |

### Resource
| `code` | Status | Situation |
|---|---|---|
| `RESOURCE_NOT_FOUND` | 404 | Entity does not exist |
| `CONFLICT` | 409 | Uniqueness violation (duplicate email, etc.) |

### Server
| `code` | Status | Situation |
|---|---|---|
| `DEPENDENCY_UNAVAILABLE` | 503 | A database, broker, or remote service is unavailable (`14-circuit-breaker.md`) |
| `INTERNAL_ERROR` | 500 | Unexpected error — never leaks internal detail |

---

## 3. Implementation — `ErrorResponse` Record

```java
/**
 * RFC 9457 problem document returned by every error response.
 * `code`, `timestamp`, and `traceId` are extension members.
 *
 * @param type      problem type URI, `about:blank` when the service has no catalog
 * @param title     HTTP reason phrase
 * @param status    numeric HTTP status
 * @param detail    what failed, without PII or internal text
 * @param instance  request URI
 * @param code      internal business code in SNAKE_UPPER_CASE
 * @param timestamp UTC instant when the handler built the body
 * @param traceId   MDC trace id, or null when the request has no trace
 */
public record ErrorResponse(
    URI type,
    String title,
    int status,
    String detail,
    URI instance,
    String code,
    Instant timestamp,
    String traceId
) {
    /**
     * Builds the problem document for the current request.
     *
     * @param status  HTTP status
     * @param code    internal business code
     * @param message descriptive detail, without PII
     * @param request current HTTP request
     * @return ErrorResponse with timestamp and traceId from MDC
     */
    public static ErrorResponse of(HttpStatus status, String code,
                                   String message, HttpServletRequest request) {
        return new ErrorResponse(
            URI.create("about:blank"),
            status.getReasonPhrase(),
            status.value(),
            message,
            URI.create(request.getRequestURI()),
            code,
            Instant.now(),
            MDC.get("traceId")
        );
    }
}
```

---

## 4. Implementation — `GlobalExceptionHandler`

Import `java.net.URI`, `java.time.Instant`, and `org.slf4j.MDC`. Import `NoResourceFoundException`, `NoHandlerFoundException`, `HttpRequestMethodNotSupportedException`, `HttpMediaTypeNotSupportedException`, `HttpMessageNotReadableException`, and `MethodArgumentTypeMismatchException` from Spring Web. Import `AccessDeniedException` and `AuthenticationException` from Spring Security, and `MediaType` and `ResponseEntity` from Spring HTTP. Every handler sets the media type through `problem(...)`. The `Exception` handler stays last so those types keep their own status.

```java
/**
 * Centralized exception handler for all REST endpoints.
 * Maps domain and framework exceptions to the standard ErrorResponse envelope.
 */
@Slf4j
@RestControllerAdvice
public class GlobalExceptionHandler {

    /**
     * Handles bean validation failures (@Valid / @Validated).
     *
     * @param ex      validation exception with details of invalid fields
     * @param request current HTTP request
     * @return 400 with all invalid field messages concatenated
     */
    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ErrorResponse> handleValidation(MethodArgumentNotValidException ex,
                                          HttpServletRequest request) {
        String message = ex.getBindingResult().getFieldErrors().stream()
            .map(e -> e.getField() + ": " + e.getDefaultMessage())
            .collect(Collectors.joining("; "));
        return problem(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", message, request);
    }

    /**
     * Handles resource not found errors.
     *
     * @param ex      resource not found exception
     * @param request current HTTP request
     * @return 404 with domain message
     */
    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<ErrorResponse> handleNotFound(ResourceNotFoundException ex,
                                        HttpServletRequest request) {
        return problem(HttpStatus.NOT_FOUND, "RESOURCE_NOT_FOUND", ex.getMessage(), request);
    }

    /**
     * Handles uniqueness constraint violations (duplicate email, existing slug, etc.).
     *
     * @param ex      conflict exception
     * @param request current HTTP request
     * @return 409 with domain message
     */
    @ExceptionHandler(ConflictException.class)
    public ResponseEntity<ErrorResponse> handleConflict(ConflictException ex,
                                        HttpServletRequest request) {
        return problem(HttpStatus.CONFLICT, "CONFLICT", ex.getMessage(), request);
    }

    /**
     * Unknown route. Boot 3.2+ raises {@code NoResourceFoundException}.
     * {@code NoHandlerFoundException} covers the older flag.
     *
     * @param request current HTTP request
     * @return 404 without an internal detail
     */
    @ExceptionHandler({NoResourceFoundException.class, NoHandlerFoundException.class})
    public ResponseEntity<ErrorResponse> handleMissingRoute(HttpServletRequest request) {
        return problem(HttpStatus.NOT_FOUND, "RESOURCE_NOT_FOUND", "Resource not found", request);
    }

    /**
     * @param request current HTTP request
     * @return 405 when the verb is not mapped
     */
    @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
    public ResponseEntity<ErrorResponse> handleMethod(HttpServletRequest request) {
        return problem(HttpStatus.METHOD_NOT_ALLOWED, "METHOD_NOT_ALLOWED",
            "HTTP method is not supported", request);
    }

    /**
     * @param request current HTTP request
     * @return 415 when the content type is not accepted
     */
    @ExceptionHandler(HttpMediaTypeNotSupportedException.class)
    public ResponseEntity<ErrorResponse> handleMediaType(HttpServletRequest request) {
        return problem(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "UNSUPPORTED_MEDIA_TYPE",
            "Content type is not supported", request);
    }

    /**
     * Malformed JSON and type mismatches are client errors, not 500s.
     *
     * @param request current HTTP request
     * @return 400 with a generic validation message
     */
    @ExceptionHandler({HttpMessageNotReadableException.class, MethodArgumentTypeMismatchException.class})
    public ResponseEntity<ErrorResponse> handleUnreadable(HttpServletRequest request) {
        return problem(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Request body or parameter is invalid", request);
    }

    /**
     * @param request current HTTP request
     * @return 403 when the caller is authenticated and not allowed
     */
    @ExceptionHandler(AccessDeniedException.class)
    public ResponseEntity<ErrorResponse> handleDenied(HttpServletRequest request) {
        return problem(HttpStatus.FORBIDDEN, "FORBIDDEN", "Access denied", request);
    }

    /**
     * Rejected argument, such as a page size above the limit (`21-pagination.md`).
     * The exception text is not returned, because a library may have written it.
     *
     * @param ex      rejected argument
     * @param request current HTTP request
     * @return 400 with a generic validation message
     */
    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<ErrorResponse> handleIllegalArgument(IllegalArgumentException ex,
                                                               HttpServletRequest request) {
        log.warn("Rejected argument on {}", request.getRequestURI(), ex);
        return problem(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Request parameter is invalid", request);
    }

    /**
     * Reached through the entry point in `18-security.md`.
     *
     * @param request current HTTP request
     * @return 401 when credentials are missing or invalid
     */
    @ExceptionHandler(AuthenticationException.class)
    public ResponseEntity<ErrorResponse> handleUnauthenticated(HttpServletRequest request) {
        return problem(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "Authentication is required", request);
    }

    /**
     * Last resort. Framework and security exceptions above must not reach this method.
     * Never leak the exception message.
     *
     * @param ex      unexpected exception
     * @param request current HTTP request
     * @return 500 with a generic message
     */
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ErrorResponse> handleUnexpected(Exception ex, HttpServletRequest request) {
        log.error("Unexpected error on {}", request.getRequestURI(), ex);
        return problem(
            HttpStatus.INTERNAL_SERVER_ERROR,
            "INTERNAL_ERROR",
            "An unexpected error occurred",
            request
        );
    }

    private static ResponseEntity<ErrorResponse> problem(HttpStatus status, String code,
                                                         String detail, HttpServletRequest request) {
        return ResponseEntity.status(status)
            .contentType(MediaType.APPLICATION_PROBLEM_JSON)
            .body(ErrorResponse.of(status, code, detail, request));
    }
}
```

---

## 5. Base Domain Exceptions

```java
/**
 * Base exception for resources not found.
 * Thrown when an entity does not exist by the given ID or search criteria.
 *
 * @param message descriptive message with the resource type and identifier searched
 */
public class ResourceNotFoundException extends RuntimeException {
    public ResourceNotFoundException(String message) {
        super(message);
    }
}

/**
 * Base exception for uniqueness conflicts.
 * Thrown when an operation violates a unique constraint (e.g., duplicate email).
 *
 * @param message descriptive message naming the field, not the raw value
 */
public class ConflictException extends RuntimeException {
    public ConflictException(String message) {
        super(message);
    }
}
```

---

## 6. Which exception is which

- Business: `ResourceNotFoundException` and `ConflictException`. Status 404 or 409. Log WARN. `detail` names the rule, not the person's data.
- Technical: validation, unreadable body, wrong media type, wrong method. Status 400, 405, or 415. Log WARN.
- Infrastructure: data-access failure, broker failure, timeout to another service. Status 503, code `DEPENDENCY_UNAVAILABLE`, when the caller can retry. Log ERROR once with an id. `detail` does not contain SQL, host names from the secret store, or class names.
- Unexpected: the `Exception` handler. Status 500, code `INTERNAL_ERROR`. Log ERROR once. It stays last.
- A runtime exception thrown from a `@Transactional` method rolls the transaction back. Do not catch it in the service and return success.

---

## 7. Per-Service Checklist

- [ ] `ErrorResponse` is the only error body and matches the RFC 9457 members in this file
- [ ] Error responses use `Content-Type: application/problem+json`
- [ ] `GlobalExceptionHandler` with `@RestControllerAdvice` in `common/exception/`
- [ ] `ResourceNotFoundException` and `ConflictException` in `common/exception/`
- [ ] No endpoint returns a stack trace or internal message in the response body
- [ ] Dedicated handlers for 404 (missing route), 405, 415, unreadable body (400), and 403, placed before the `Exception` fallback
- [ ] Fallback handler (`Exception.class`) present, last, and logging server-side only
- [ ] MDC `traceId` included in every error response
- [ ] Unit tests on `GlobalExceptionHandler` covering every handler, including that a missing route is not a 500
