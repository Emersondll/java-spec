# Docker and deployment

The image major matches `java.version` (`01-versions.md`). The sample uses 25. Alpine tags do not exist for every release, so the default is the official Temurin image. Use an alpine tag only when it exists for that major.

## Docker image

### Multi-stage build

```dockerfile
# JAVA_MAJOR matches pom.xml java.version
# Also declare the arg inside the stage when a later instruction needs it.
ARG JAVA_MAJOR=25
FROM eclipse-temurin:${JAVA_MAJOR}-jdk AS builder

WORKDIR /app

COPY .mvn .mvn
COPY mvnw pom.xml ./
RUN chmod +x mvnw && ./mvnw -q dependency:go-offline

COPY src ./src
RUN ./mvnw -q package -DskipTests

FROM eclipse-temurin:${JAVA_MAJOR}-jre

LABEL maintainer="Emerson Lima"
LABEL description="Service image. Java major matches the build."

WORKDIR /app

RUN groupadd --system appgroup && useradd --system --gid appgroup appuser

COPY --from=builder /app/target/*.jar /app/application.jar

USER appuser
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/application.jar"]
```

The block below is an optional single-stage runtime when the JAR is already built. Prefer the multi-stage file above for CI.

```dockerfile
ARG JAVA_MAJOR=25
FROM eclipse-temurin:${JAVA_MAJOR}-jre AS production

WORKDIR /app

RUN groupadd --system appgroup && useradd --system --gid appgroup appuser \
    && apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*
COPY target/user-service-*.jar application.jar
RUN chown appuser:appgroup /app
USER appuser

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -fsS http://localhost:8080/actuator/health/liveness || exit 1

EXPOSE 8080
ENV SPRING_PROFILES_ACTIVE=prod
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=75", "-jar", "application.jar"]
```

### Performance Optimized Layers

```dockerfile
# Dockerfile with layer optimization for smaller image

ARG JAVA_MAJOR=25
FROM eclipse-temurin:${JAVA_MAJOR}-jre AS production

WORKDIR /app

RUN groupadd --system appgroup && useradd --system --gid appgroup appuser \
    && apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*
COPY target/user-service-1.0.0.jar ./application.jar
USER appuser

EXPOSE 8080
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75"

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -fsS http://localhost:8080/actuator/health/liveness || exit 1

ENTRYPOINT ["java", "-jar", "application.jar"]
```

## Docker Compose for Local Development

```yaml
# docker-compose.yml - Local development environment (Docker Compose — no Kubernetes)

version: '3.9'

services:
  # MongoDB Database (database-per-service pattern — one instance per service)
  mongo:
    image: mongo:MONGO_MAJOR
    container_name: user-service-db
    environment:
      MONGO_INITDB_DATABASE: user_service
    ports:
      - "27017:27017"
    volumes:
      - mongo_data:/data/db
    healthcheck:
      test: ["CMD", "mongosh", "--eval", "db.adminCommand('ping')"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - user-service-network

  # Spring Boot Application
  app:
    build:
      context: .
      dockerfile: Dockerfile
    container_name: user-service-app
    depends_on:
      mongo:
        condition: service_healthy
    environment:
      SPRING_PROFILES_ACTIVE: dev
      SPRING_DATA_MONGODB_URI: mongodb://mongo:27017/user_service
    ports:
      - "8080:8080"
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/actuator/health/liveness"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 40s
    networks:
      - user-service-network

  # Prometheus for metrics collection
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    environment:
      TZ: UTC
    volumes:
      - ./docker/prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    ports:
      - "9090:9090"
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.path=/prometheus'
    networks:
      - user-service-network

  # Grafana for dashboards
  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    environment:
      GF_SECURITY_ADMIN_PASSWORD: admin
      GF_USERS_ALLOW_SIGN_UP: false
    volumes:
      - grafana_data:/var/lib/grafana
      - ./docker/grafana/dashboards:/etc/grafana/provisioning/dashboards
      - ./docker/grafana/datasources:/etc/grafana/provisioning/datasources
    ports:
      - "3000:3000"
    depends_on:
      - prometheus
    networks:
      - user-service-network

networks:
  user-service-network:
    driver: bridge

volumes:
  mongo_data:
  prometheus_data:
  grafana_data:
```

## CI/CD Pipeline

> The complete CI/CD pipeline configuration (GitHub Actions, secrets management, Docker image build and push) is documented in **[31-cicd.md](31-cicd.md)**.
>
> Key steps covered there:
> - `./mvnw verify` with MongoDB service container
> - Docker multi-stage build and push to registry
> - Secret injection via GitHub Secrets (`${{ secrets.X }}`)
> - Image vulnerability scan (Trivy) before push
> - ArgoCD GitOps deployment flow

## Health Checks and Monitoring

### Docker Health Check

```dockerfile
# curl is installed in the image before the process drops to appuser
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -fsS http://localhost:8080/actuator/health/liveness || exit 1
```

### Docker Compose Health Probes

```yaml
# In docker-compose.yml service definition
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost:8080/actuator/health/liveness"]
  interval: 30s
  timeout: 5s
  retries: 3
  start_period: 40s
```

## Environment Configuration

> See also: **[24-profiles.md](24-profiles.md)** — authoritative reference for all profile-specific YAML configuration (dev, test, prod) including MongoDB vs JPA variants.

```yaml
# application-prod.yml - Production overrides (no defaults for sensitive values)

spring:
  application:
    name: user-service
  data:
    mongodb:
      uri: ${MONGODB_URI}           # Required — no default in production
      auto-index-creation: false
  jackson:
    deserialization:
      fail-on-null-for-primitives: false

management:
  endpoints:
    web:
      exposure:
        include: health,info,metrics,prometheus
  endpoint:
    health:
      show-details: never
      probes:
        enabled: true
  tracing:
    sampling:
      probability: 0.1   # 10% in prod
  otlp:
    tracing:
      endpoint: http://otel-collector:4318/v1/traces

server:
  port: 8080
  compression:
    enabled: true
    min-response-size: 1024
```

## Deployment Checklist

- [ ] Dockerfile is multi-stage, Temurin major matches `java.version`, runtime is a JRE, process is not root
- [ ] Non-root user created with `groupadd` and `useradd` on the Temurin image
- [ ] HEALTHCHECK calls `/actuator/health/liveness` with `curl` installed before the user switch
- [ ] Container memory uses `-XX:MaxRAMPercentage` rather than a fixed heap that ignores the cgroup limit
- [ ] `SPRING_PROFILES_ACTIVE` is set in the runtime environment, not baked as a secret
- [ ] Health check endpoints: `/actuator/health/liveness` and `/actuator/health/readiness`
- [ ] Docker image size < 200MB
- [ ] Docker Compose service has `healthcheck` with `start_period: 40s`
- [ ] `MONGODB_URI` env var configured without default in prod (not `${URI:default-value}`)
- [ ] `GATEWAY_TOKEN` injected from environment (never hardcoded)
- [ ] CI/CD pipeline configured per `31-cicd.md`
- [ ] Graceful shutdown: `server.shutdown: graceful` in prod YAML

---

*Maintained by [Emerson Lima](https://github.com/Emersondll)*
