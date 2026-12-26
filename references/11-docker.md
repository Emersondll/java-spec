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
RUN ./mvnw -q package -DskipTests -Dcheckstyle.skip   # the pipeline already ran both

FROM eclipse-temurin:${JAVA_MAJOR}-jre

LABEL maintainer="Emerson Lima"
LABEL description="Service image. Java major matches the build."

WORKDIR /app

RUN groupadd --system appgroup && useradd --system --gid appgroup appuser \
    && apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

COPY --from=builder /app/target/*.jar /app/application.jar

USER appuser
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -fsS http://localhost:8080/actuator/health/liveness || exit 1

ENTRYPOINT ["java", "-XX:MaxRAMPercentage=75", "-XX:+ExitOnOutOfMemoryError", "-jar", "/app/application.jar"]
```

`curl` is there for the health check only. Kubernetes uses its own probes, so an image that runs only there drops `curl` and `HEALTHCHECK`. A Gradle build changes the builder stage (`26-gradle.md`).

## Docker Compose for Local Development

```yaml
# docker-compose.yml - Local development environment (Docker Compose — no Kubernetes)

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
      MONGODB_URI: mongodb://mongo:27017/user_service
      GATEWAY_TOKEN: ${GATEWAY_TOKEN}
    ports:
      - "8080:8080"
    networks:
      - user-service-network

networks:
  user-service-network:
    driver: bridge

volumes:
  mongo_data:
```

Compose uses the `HEALTHCHECK` of the image. Prometheus, Grafana, Loki, and Tempo are in `12-otel.md`. The pipeline is in `31-cicd.md`, and the profile files are in `24-profiles.md`.

## Deployment Checklist

- [ ] Dockerfile is multi-stage, Temurin major matches `java.version`, runtime is a JRE, process is not root
- [ ] Non-root user created with `groupadd` and `useradd` on the Temurin image
- [ ] HEALTHCHECK calls `/actuator/health/liveness` with `curl` installed before the user switch
- [ ] Container memory uses `-XX:MaxRAMPercentage` rather than a fixed heap that ignores the cgroup limit
- [ ] `SPRING_PROFILES_ACTIVE` is set in the runtime environment, not baked as a secret
- [ ] `MONGODB_URI` env var configured without default in prod (not `${URI:default-value}`)
- [ ] `GATEWAY_TOKEN` injected from environment (never hardcoded)
- [ ] CI/CD pipeline configured per `31-cicd.md`
- [ ] Graceful shutdown: `server.shutdown: graceful` in prod YAML
