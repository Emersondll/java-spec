# Circuit breaker — Resilience4j

> See also: `13-sync-async.md` for which calls are synchronous, `28-idempotency.md` for the key on a call that charges, `38-platform.md` for the bulkhead.

A circuit breaker stops calling a remote service that is failing, so its failure does not occupy every thread of this one. States: CLOSED (calls pass), OPEN (calls are rejected at once), HALF_OPEN (a few trial calls decide which way to go).

## When to use it

| Call | Breaker |
|---|---|
| HTTP call to a partner or another service | Yes, with connect and read timeouts |
| The service's own database | No. The pool timeout and the transaction handle it (`33-data.md`) |
| Publishing to the broker | No. The outbox relay retries (`34-messaging.md`) |
| In-process code | No |

## Dependency

Use `spring-cloud-starter-circuitbreaker-resilience4j` and let the Spring Cloud train manage the version (`01-versions.md`).

```xml
<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-starter-circuitbreaker-resilience4j</artifactId>
</dependency>
```

A direct dependency, only when the Cloud starter is not on the classpath, is `resilience4j-spring-boot3` on Boot 3 and `resilience4j-spring-boot4` on Boot 4. The Boot 3 artifact fails startup on Boot 4. The annotations need Spring AOP on the classpath: `spring-boot-starter-aop` on Boot 3, `spring-boot-starter-aspectj` on Boot 4.

## Configuration

```yaml
resilience4j:
  circuitbreaker:
    configs:
      default:
        sliding-window-size: 20
        minimum-number-of-calls: 10
        failure-rate-threshold: 50
        slow-call-duration-threshold: 2s
        slow-call-rate-threshold: 50
        wait-duration-in-open-state: 60s
        permitted-number-of-calls-in-half-open-state: 3
        record-exceptions:
          - org.springframework.web.client.ResourceAccessException
          - org.springframework.web.client.HttpServerErrorException
        # A 4xx is this service's mistake, not an outage of the partner.
        ignore-exceptions:
          - org.springframework.web.client.HttpClientErrorException
    instances:
      payment-gateway:
        base-config: default
        failure-rate-threshold: 30

  retry:
    instances:
      shipping-quote:
        max-attempts: 3
        wait-duration: 500ms
        enable-exponential-backoff: true
        exponential-backoff-multiplier: 2
        enable-randomized-wait: true
        retry-exceptions:
          - org.springframework.web.client.ResourceAccessException
          - org.springframework.web.client.HttpServerErrorException
```

Retry only an idempotent call. A quote or a lookup qualifies. A charge does not, unless the partner accepts an idempotency key and every attempt sends the same one.

Timeouts are set on the HTTP client, not on the breaker. A call with no read timeout never fails, so the breaker never opens.

## The call

```java
/**
 * Client for the payment gateway.
 *
 * @author Emerson Lima
 */
@Component
public class PaymentGatewayClient {

    private final RestClient restClient;

    /**
     * @param restClient client configured with the base URL, credentials, and both timeouts
     */
    public PaymentGatewayClient(RestClient restClient) {
        this.restClient = restClient;
    }

    /**
     * Charges an order. Not retried here: the caller repeats it with the same key.
     *
     * @param request        order id and amount
     * @param idempotencyKey key the gateway uses to recognize a repeated charge
     * @return the gateway's answer
     * @throws CallNotPermittedException if the breaker is open
     * @throws ResourceAccessException   if the call times out or cannot connect
     */
    @CircuitBreaker(name = "payment-gateway")
    public PaymentResponse charge(PaymentRequest request, String idempotencyKey) {
        return restClient.post()
            .uri("/payments")
            .header("Idempotency-Key", idempotencyKey)
            .body(request)
            .retrieve()
            .body(PaymentResponse.class);
    }
}
```

`RestClient` needs `spring-boot-starter-restclient` on Boot 4. A Boot 3 project that already uses `RestTemplate` keeps it.

The annotation works through a proxy. A call from another method of the same class skips the breaker.

Do not call the client inside a database transaction. Credentials come from configuration (`31-cicd.md`), never from a constant.

## Failure

Do not catch the failure in the controller to build a private body. Add these handlers to `GlobalExceptionHandler` (`19-errors.md`):

```java
/**
 * The breaker is open, or the remote call timed out or failed.
 *
 * @param ex      failure of the remote call
 * @param request current HTTP request
 * @return 503, so the caller knows it can retry
 */
@ExceptionHandler({CallNotPermittedException.class, ResourceAccessException.class, HttpServerErrorException.class})
public ResponseEntity<ErrorResponse> handleDependency(Exception ex, HttpServletRequest request) {
    log.error("Dependency unavailable on {}", request.getRequestURI(), ex);
    return problem(HttpStatus.SERVICE_UNAVAILABLE, "DEPENDENCY_UNAVAILABLE",
        "A required service is unavailable", request);
}
```

A timeout on a charge does not say whether the charge happened. The caller repeats it with the same idempotency key, or the service queries the gateway. Do not report it as declined.

## Fallback

Add a fallback only when its answer is still true: a cached exchange rate with a known age, an empty list of recommendations. Do not return an invented transaction id or a `PENDING` status that no process will settle. When there is no true answer, 503 is the answer.

```java
@CircuitBreaker(name = "recommendations", fallbackMethod = "noRecommendations")
public List<Recommendation> recommend(String userId) {
    return client.fetch(userId);
}

private List<Recommendation> noRecommendations(String userId, Exception ex) {
    log.warn("Recommendations unavailable. userId={}", userId, ex);
    return List.of();
}
```

The fallback has the same parameters and return type, plus the exception last.

## Metrics

```promql
# 1 while the breaker is open
resilience4j_circuitbreaker_state{name="payment-gateway", state="open"}

# failure rate in percent
resilience4j_circuitbreaker_failure_rate{name="payment-gateway"}
```

Alert when a breaker stays open. Do not write a custom health indicator for it, and do not make readiness depend on a partner's breaker: every instance would leave the load balancer because of someone else's outage.

## Checklist

- [ ] Connect and read timeouts are set on the client
- [ ] 4xx answers do not count as failures
- [ ] Retry only on idempotent calls, with backoff, jitter, and a cap
- [ ] A charge sends an idempotency key
- [ ] Open breaker and timeout return 503 `DEPENDENCY_UNAVAILABLE` from the central handler
- [ ] A fallback, if any, returns something true
- [ ] Tests cover success, timeout, 500, and the open breaker (`37-more-tests.md`)
