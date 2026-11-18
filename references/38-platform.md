# Optional platform

Each section applies only when the project already has that stack, or the user asks for it. Do not add these dependencies to a service that does not need them. Quarkus, Micronaut, and Jakarta EE are out of scope.

Versions come from `01-versions.md`.

## Architecture choice

- A new service uses the layered layout in `04-architecture.md`.
- Hexagonal (`05-hexagonal.md`) only when the project is already hexagonal or the user asks. Clean Architecture here means the same rule: domain code does not depend on Spring or on a driver. Do not create a third tree of packages for the same rule.
- DDD aggregates, bounded contexts, and domain events only when the project already models them or the user asks. A CRUD service stays a service with one reason to change. A domain event that leaves the process is the event in `20-rabbitmq.md`, not a new bus.
- An ADR is written when the repository already keeps ADRs or the user asks. One decision, the choice, and the reason. Do not add an ADR for a rule this spec already fixes.

## Feature flags

A risky change can sit behind a boolean in configuration, default off in prod, removed after rollout. The flag is read in the service that branches. Do not add a flag vendor or a flag service unless the project already has one.

## WebFlux

Only when `spring-boot-starter-webflux` is already a dependency, or the user asks for a reactive service. Do not add WebFlux to an MVC service. Do not mix `spring-boot-starter-webmvc` and WebFlux in one application.

- Handlers return `Mono` or `Flux`. A blocking JDBC call does not run on the event loop. Put it on a bounded elastic scheduler, or keep the service on MVC.
- Backpressure: `limitRate` on a stream the service produces, and a bound on a stream it consumes. Do not collect an unbounded partner response into a list.
- Errors still use `19-errors.md` and `application/problem+json`.
- Tests use `WebTestClient`.

## Spring Batch

Only when `spring-boot-starter-batch` is present or the user asks for a job.

- A job has a name, steps, and a chunk size. The reader, processor, and writer are the types the job calls.
- Job metadata uses the same database as the service, in Batch's own tables, created by the migration tool. Do not run `ddl-auto: update` to create them.
- A failed chunk rolls back. The skip or retry policy is explicit. A poison item is skipped or failed, not retried forever.
- The job does not run on every application start unless it is a scheduled job the user asked for. Tests use the Batch test slice with Testcontainers when they need the database.

## Spring Integration

Only when the project already uses `spring-integration` or the user asks. Do not add an integration flow in front of a `RabbitTemplate` or a `KafkaTemplate` that already does the job.

- A flow has a named channel and an error channel. The error channel logs once and routes to the dead letter the broker file already defines.
- Do not hide a business rule inside an XML flow. Java DSL or the annotations the project already uses.

## Spring Cloud past the BOM

The BOM import is in `25-maven.md` and `26-gradle.md`. Config server, a discovery client, and a gateway are added only when that service is the config server, a client of one, or the BFF gateway. Do not add Eureka to a single service. OpenFeign stays on the BFF, as the index says.

## Threads, pools, bulkhead, load balancing

- Java 21 or newer: `spring.threads.virtual.enabled: true` only when the user asks or the project already enables it. Do not pool virtual threads. Blocking JDBC is allowed on virtual threads. CPU-bound work stays on a platform pool sized near the CPU count.
- Before Java 21, a blocking pool is sized in the prod profile and documented. Do not create an unbounded `Executors.newCachedThreadPool`.
- A Resilience4j bulkhead isolates a dependency that can occupy every thread. Use it when `14-circuit-breaker.md`'s breaker is not enough and the user asks, or the project already has a bulkhead. The full call is rejected when the bulkhead is full. It is not queued without a bound.
- Load balancing: on Kubernetes the Service is the balancer. Add Spring Cloud LoadBalancer only on a service that already uses discovery. Do not add a load-balancer dependency to a single instance.

## Garbage collection and leaks

Do not change the collector as part of an unrelated change. The container already sets `MaxRAMPercentage`. G1 is the default. ZGC only when the user asks and the Java level supports it.

A leak investigation follows scenario 25 in `36-scenarios.md`.

## Graceful shutdown

`server.shutdown: graceful` and a `spring.lifecycle.timeout-per-shutdown-phase` long enough for in-flight requests and for a consumer to finish the current message and ack. Readiness fails on shutdown so the load balancer stops sending traffic. A consumer stops taking new deliveries before the process exits.

## Kubernetes, Helm, volumes, networks

`31-cicd.md` covers manifests, secrets, and Argo CD when that is the pipeline. This section is the gap.

- Probes: liveness is process up (`/actuator/health/liveness`). Readiness includes the database and the broker (`/actuator/health/readiness`). Do not point liveness at readiness.
- Resources: requests and limits are set. The memory limit matches the JVM percentage in the image. A missing limit is a defect in a chart the user asked to write.
- ConfigMap for non-secret configuration. Secret for credentials. Do not put a secret in a ConfigMap or in the image.
- A volume is for a real disk need (a temporary upload directory). Do not mount a volume to hide configuration that belongs in the environment.
- The pod network is the platform network. Do not document host networking.
- Helm, only when the repository already has a chart or the user asks: one chart per service, values for image tag, replicas, and resource limits, `helm template` rendered in CI. Rollback is `helm rollback <release> <revision>` to the previous image, subject to the schema rule in `33-data.md`. Do not add a chart to a repository that deploys with plain manifests.

## Other CI systems

`31-cicd.md` is GitHub Actions. Use the system the repository already has.

The pipeline, whatever the product, does the same work:

1. Checkout the commit.
2. Use the committed wrapper and the Java version from the toolchain.
3. `./mvnw -B verify` or `./gradlew check`.
4. Scan dependencies (Trivy or the scanner already configured).
5. Build the image from `11-docker.md`.
6. Publish the image and the jar only from a release branch or a tag, not from a failing pipeline.

GitLab CI: `.gitlab-ci.yml` stages `test`, `scan`, `image`. The image job uses the Docker socket or the project's existing builder. Secrets are CI variables, masked.

Jenkins: a `Jenkinsfile` with the same stages. Credentials from the Jenkins credential store, not from the file.

Azure Pipelines: `azure-pipelines.yml` with the same stages. Secrets from the variable group.

Do not add a second pipeline file for a system the repository does not use.

## PMD

`27-maven-advanced.md` states when PMD is added. The same rule on Gradle: the PMD plugin only when the build already has it or the user asks. Failures fail the build.

## Deploy and publish

Publish the jar to the repository the project already uses (GitHub Packages, Nexus, Artifactory). Do not add a new registry. The version is the project version, not a floating `latest` for a release. `latest` may tag a dev image. A rollback uses the previous immutable tag.
