# Docker & OpenTelemetry Stack - Complete Observability

> **Author:** Emerson Lima — [github.com/Emersondll](https://github.com/Emersondll)
>
> See also: **10-observability.md** — application-level instrumentation (MDC, metrics, logging)
> See also: **25-maven.md** — complete managed dependency list (never pin OTel versions manually)
> See also: **11-docker.md** — base Docker and Docker Compose setup

## Architecture

```
app ── OTLP traces, logs ──> OpenTelemetry Collector ──> Tempo (traces)
 │                                                  └──> Loki (logs)
 └── /actuator/prometheus <── scraped by Prometheus
Grafana reads Prometheus, Loki, and Tempo
```

Metrics reach Prometheus by one path only, the scrape. Exporting them through the collector as well counts everything twice.

---

## Docker Compose Configuration

This stack is for local development. Replace `COLLECTOR_VERSION`, `LOKI_VERSION`, `TEMPO_VERSION`, `PROMETHEUS_VERSION`, and `GRAFANA_VERSION` with pinned releases (`01-versions.md`). Loki and Tempo change their configuration format between releases, so `latest` breaks this file without warning.

```yaml
# docker-compose.yml
services:
  app:
    build: .
    depends_on:
      mongo:
        condition: service_healthy
      otel-collector:
        condition: service_started
    environment:
      SPRING_PROFILES_ACTIVE: dev
      MONGODB_URI: mongodb://mongo:27017/app
      GATEWAY_TOKEN: ${GATEWAY_TOKEN}
    ports:
      - "8080:8080"

  mongo:
    image: mongo:MONGO_MAJOR
    volumes:
      - mongo_data:/data/db
    healthcheck:
      test: ["CMD", "mongosh", "--eval", "db.adminCommand('ping')"]
      interval: 10s
      timeout: 5s
      retries: 5

  otel-collector:
    image: otel/opentelemetry-collector-contrib:COLLECTOR_VERSION
    command: ["--config=/etc/otel-collector-config.yaml"]
    volumes:
      - ./otel-collector-config.yaml:/etc/otel-collector-config.yaml:ro
    ports:
      - "4317:4317"  # OTLP gRPC
      - "4318:4318"  # OTLP HTTP
    depends_on:
      - loki
      - tempo

  prometheus:
    image: prom/prometheus:PROMETHEUS_VERSION
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus_data:/prometheus
    ports:
      - "9090:9090"

  loki:
    image: grafana/loki:LOKI_VERSION
    command: ["-config.file=/etc/loki/local-config.yaml"]
    volumes:
      - ./loki-config.yml:/etc/loki/local-config.yaml:ro
      - loki_data:/loki
    ports:
      - "3100:3100"

  tempo:
    image: grafana/tempo:TEMPO_VERSION
    command: ["-config.file=/etc/tempo-config.yaml"]
    volumes:
      - ./tempo-config.yml:/etc/tempo-config.yaml:ro
      - tempo_data:/var/tempo
    ports:
      - "3200:3200"  # OTLP stays inside the network. The collector owns host port 4317

  grafana:
    image: grafana/grafana:GRAFANA_VERSION
    environment:
      GF_SECURITY_ADMIN_PASSWORD: ${GRAFANA_ADMIN_PASSWORD}
      GF_USERS_ALLOW_SIGN_UP: "false"
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning/datasources:/etc/grafana/provisioning/datasources:ro
    ports:
      - "3000:3000"
    depends_on:
      - prometheus
      - loki
      - tempo

volumes:
  mongo_data:
  prometheus_data:
  loki_data:
  tempo_data:
  grafana_data:
```

The collector image has no shell and no `curl`, so a `curl` health check on it never passes and anything waiting for `service_healthy` never starts. The application retries its exports, so `service_started` is enough.

---

## Configuration Files

### otel-collector-config.yaml

```yaml
receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318

processors:
  batch:
    send_batch_size: 1000
    timeout: 10s
    send_batch_max_size: 2000

exporters:
  otlphttp/loki:
    endpoint: http://loki:3100/otlp
  otlp/tempo:
    endpoint: tempo:4317
    tls:
      insecure: true

service:
  pipelines:
    traces:
      receivers: [otlp]
      processors: [batch]
      exporters: [otlp/tempo]
    logs:
      receivers: [otlp]
      processors: [batch]
      exporters: [otlphttp/loki]
```

Sampling is decided once, in the application (`management.tracing.sampling.probability`). Add `tail_sampling` here only when the application sends 100% and the collector must keep every error. Two sampling steps multiply: 10% of 10% leaves 1%.

### prometheus.yml

```yaml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: java-app
    metrics_path: /actuator/prometheus
    static_configs:
      - targets: ['app:8080']
```

### loki-config.yml

```yaml
auth_enabled: false

server:
  http_listen_port: 3100

common:
  path_prefix: /loki
  replication_factor: 1
  ring:
    kvstore:
      store: inmemory
  storage:
    filesystem:
      chunks_directory: /loki/chunks
      rules_directory: /loki/rules

schema_config:
  configs:
    - from: 2024-04-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h
```

### tempo-config.yml

```yaml
server:
  http_listen_port: 3200

distributor:
  receivers:
    otlp:
      protocols:
        grpc:
          endpoint: 0.0.0.0:4317

storage:
  trace:
    backend: local
    wal:
      path: /var/tempo/wal
    local:
      path: /var/tempo/blocks
```

Check the files against the pinned version before starting the stack:

```bash
otelcol-contrib validate --config=otel-collector-config.yaml
loki -verify-config -config.file=loki-config.yml
tempo -config.verify=true -config.file=tempo-config.yml
```

---

## Java Application Instrumentation

### Dependencies

The Spring Boot BOM manages the versions. Do not pin them, and do not add `opentelemetry-sdk` directly.

- Boot 3: `micrometer-tracing-bridge-otel`, `opentelemetry-exporter-otlp`, `micrometer-registry-prometheus`
- Boot 4: `spring-boot-starter-opentelemetry`, `micrometer-registry-prometheus`

### application.yml

The endpoint property was renamed in Boot 4, and Boot 4 ignores the old name.

```yaml
# Boot 3
management:
  otlp:
    tracing:
      endpoint: http://otel-collector:4318/v1/traces
```

```yaml
# Boot 4
management:
  opentelemetry:
    tracing:
      export:
        otlp:
          endpoint: http://otel-collector:4318/v1/traces
```

```yaml
# Both
management:
  endpoints:
    web:
      exposure:
        include: health,info,metrics,prometheus
  tracing:
    sampling:
      probability: 1.0  # dev and test. 0.1 in prod (24-profiles.md)
```

The `OTEL_*` environment variables configure the OpenTelemetry Java agent. Do not rely on them with the Micrometer bridge.

### Logs

Boot does not send logs over OTLP by itself. Choose one path:

- Write to stdout and let the platform collect it. This is the default. From Boot 3.4, `logging.structured.format.console: ecs` prints valid JSON. A hand-written JSON pattern breaks on the first quote in a message.
- Add the OpenTelemetry Logback appender and set the OTLP logging endpoint: `management.otlp.logging.endpoint` on Boot 3.4 and later, `management.opentelemetry.logging.export.otlp.endpoint` on Boot 4. The Loki pipeline above receives nothing until this is done.

### Java Code with Instrumentation

```java
/**
 * Service with OpenTelemetry instrumentation.
 * 
 * Instrumentation automatically captures:
 * - Method execution time
 * - Exceptions
 * - HTTP requests/responses
 * - Database queries
 * - Distributed context (trace ID)
 */
@Service
@Transactional
@Slf4j
public class UserService {
    
    private final UserRepository userRepository;
    private final Tracer tracer;  // OpenTelemetry Tracer
    private final MeterRegistry meterRegistry;
    
    /**
     * Constructor injection.
     * 
     * @param userRepository user repository
     * @param tracer OpenTelemetry tracer
     * @param meterRegistry metrics registry
     */
    public UserService(
        UserRepository userRepository,
        Tracer tracer,
        MeterRegistry meterRegistry
    ) {
        this.userRepository = Objects.requireNonNull(userRepository);
        this.tracer = Objects.requireNonNull(tracer);
        this.meterRegistry = Objects.requireNonNull(meterRegistry);
    }
    
    /**
     * Create user with automatic instrumentation.
     * 
     * Automatically instrumented by Micrometer Tracing + OpenTelemetry:
     * - Trace ID: Propagated across services
     * - Span: Method execution tracked
     * - Metrics: Timing and counters
     * - Logs: Context data included
     * 
     * @param request user creation request
     * @return created user response
     */
    public UserResponse createUser(CreateUserRequest request) {
        // Trace ID automatically in logs and metrics
        
        // Create custom span for specific operation
        Span span = tracer.spanBuilder("email-validation")
            .startSpan();
        
        try (Scope scope = span.makeCurrent()) {
            validateEmail(request.email());
            span.setStatus(StatusCode.OK);
        } catch (Exception e) {
            span.setStatus(StatusCode.ERROR);
            span.recordException(e);
            throw e;
        } finally {
            span.end();
        }
        
        User user = createAndPersistUser(request);
        
        log.info("User created. userId={}", user.getId());
        meterRegistry.counter("user.created").increment();
        
        return UserResponse.fromDomain(user);
    }
}
```

---

## Grafana Datasources Configuration

### grafana/provisioning/datasources/datasources.yml

```yaml
apiVersion: 1

datasources:
  - name: Prometheus
    uid: prometheus
    type: prometheus
    url: http://prometheus:9090
    isDefault: true

  - name: Loki
    uid: loki
    type: loki
    url: http://loki:3100

  - name: Tempo
    uid: tempo
    type: tempo
    url: http://tempo:3200
    jsonData:
      tracesToLogsV2:
        datasourceUid: loki
        filterByTraceID: true
```

---

## Quick Start Commands

```bash
docker compose up -d
docker compose logs -f app
docker compose down        # add -v to delete the data too
```

Grafana is on port 3000, Prometheus on 9090, Loki on 3100, and Tempo on 3200.

---

## Queries

```promql
# Heap in use
sum(jvm_memory_used_bytes{area="heap"})

# Request rate
sum(rate(http_server_requests_seconds_count[5m]))

# Share of 5xx answers
sum(rate(http_server_requests_seconds_count{status=~"5.."}[5m])) / sum(rate(http_server_requests_seconds_count[5m]))

# P95. Needs management.metrics.distribution.percentiles-histogram.http.server.requests: true
histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))
```

```logql
{service_name="java-application"} | severity_text="ERROR"
```

```traceql
{ resource.service.name = "java-application" && status = error }
{ resource.service.name = "java-application" && duration > 1s }
```

---

## Production Checklist

- [ ] Tracing endpoint uses the property name of the project's Boot line
- [ ] OTLP endpoint set to OTel Collector
- [ ] Sampling is 0.1 in prod and is applied in one place only
- [ ] Custom metrics implemented
- [ ] Traces exported to Tempo
- [ ] Logs aggregated in Loki
- [ ] Metrics scraped by Prometheus
- [ ] Grafana dashboards created
- [ ] Alerts configured in Prometheus
- [ ] Retention policies set (7-30 days)
- [ ] Performance impact monitored
- [ ] Security (TLS for OTLP, auth for Grafana)

