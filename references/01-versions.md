# Version matrix — Java 17+ and Spring Boot

This file is the authority for language level, Boot generation, starters, and tool floors. Another reference that shows a version token must be filled from this file for the project's line. Do not reuse a number from an older copy of an example.

Confirm the current patch on the project BOM or on start.spring.io before writing a new parent version. The floors below are minimums that are known to understand the bytecode. A newer patch in the same line is the right choice.

## Language

| Release | Role | Use it for |
|---|---|---|
| Java 17 | Floor. Still valid. | Records, sealed classes, pattern matching for `instanceof`, text blocks, switch expressions |
| Java 21 | LTS | Virtual threads, record patterns, pattern matching for `switch`, sequenced collections |
| Java 25 | Current LTS for a new service | The same features as 21, plus later library and JVM improvements. Prefer 25 or 21 for a new service |
| Java 22, 23, 24, 26, and newer | Supported when the project already declares them | Only the features that release actually contains |

Do not upgrade `java.version` as a side effect of another task. Do not call a Java 21 API from a Java 17 source level.

Virtual threads (`spring.threads.virtual.enabled=true`) are a Java 21+ option for blocking I/O. Load-test them. Do not pool virtual threads.

## Spring Boot generations

Both generations, and every Boot 3.x release back to 3.0, are in scope on Java 17 or newer. Stay on the line the Maven parent or the Gradle Spring Boot plugin declares. Boot 3.0–3.3 still use `@MockBean`. From 3.4, prefer `@MockitoBean`.

| | Boot 3.4 and 3.5 | Boot 4 |
|---|---|---|
| Java | 17+ | 17+ (25 is a good default for a new service) |
| Spring Framework | 6 | 7 |
| Jakarta | EE 10 | EE 11 |
| Jackson | 2, `com.fasterxml.jackson.databind` | 3, `tools.jackson.databind`. Annotations stay in `com.fasterxml.jackson.annotation` |
| Web starter | `spring-boot-starter-web` | `spring-boot-starter-webmvc` |
| HTTP client | `RestClient` or `RestTemplate` via the web starter | Add `spring-boot-starter-restclient`. `RestTemplate` is deprecated. The web starter no longer brings the client |
| Test starter | `spring-boot-starter-test` | `spring-boot-starter-webmvc-test` and the matching `*-test` starter. `@SpringBootTest` does not configure MockMvc unless `@AutoConfigureMockMvc` is present |
| Bean mock | `@MockitoBean` on 3.4+. `@MockBean` still exists until Boot 4 | `@MockitoBean` and `@MockitoSpyBean` only. `@MockBean` is gone |
| Testcontainers | 1.x, `org.testcontainers.containers` | 2.x, prefixed artifacts such as `org.testcontainers.postgresql` |
| JUnit | Jupiter 5, managed by the parent | Jupiter 6, managed by the parent |
| springdoc | 2.8.x (2.8.15 or newer on Boot 3.5) | 3.0.x (3.0.1 or newer) |
| Resilience4j starter | `resilience4j-spring-boot3` | `resilience4j-spring-boot4` |
| OTLP trace endpoint | `management.otlp.tracing.endpoint` | `management.opentelemetry.tracing.export.otlp.endpoint`. The old key is ignored |
| Tracing dependencies | `micrometer-tracing-bridge-otel` and `opentelemetry-exporter-otlp` | `spring-boot-starter-opentelemetry` |
| Null into a primitive | Boot 3 accepts null by default | Boot 4 / Jackson 3 may reject it. Set `spring.jackson.deserialization.fail-on-null-for-primitives: false` only to keep an existing contract |

Spring Cloud trains, confirmed against the Boot line before copying a patch:

| Boot line | Spring Cloud train |
|---|---|
| 3.4.x | 2024.0.x |
| 3.5.x | 2025.0.x |
| 4.0.x | 2025.1.x |
| 4.2.x | 2026.0.x |

For a Boot line that is not listed, such as 4.1.x, read the supported-versions table of Spring Cloud before choosing. Do not guess from the nearest row.

Prefer `spring-cloud-starter-circuitbreaker-resilience4j` and let the train manage the version. A direct Resilience4j dependency uses the artifact for that Boot generation. `resilience4j-spring-boot3` does not start on Boot 4.

## Tool floors

JaCoCo is not managed by the Boot BOM. Newer JaCoCo reads older class files, so one current release covers the floor and the newer JDKs.

| Project Java | Minimum JaCoCo |
|---|---|
| 17 | 0.8.8 |
| 21 | 0.8.11 |
| 25 | 0.8.14 |
| 26 | 0.8.15 |
| newer than 26 | the first release whose notes say it supports that class-file version |

SpotBugs 4.8.3.1 does not understand current class files.

| Project Java | Minimum SpotBugs |
|---|---|
| 17 through 24 | a current 4.9 line is fine; do not pin 4.8.3.1 |
| 25 | 4.9.7 |
| 26 | 4.10.5 |

## Container images

`MONGO_MAJOR` and `POSTGRES_MAJOR` in other files are not image tags. Replace them with the major the service already runs. A new service uses the current stable major of that engine. Do not keep a major copied from an old example.

The observability versions in `12-otel.md` are tokens too. The collector, Loki, and Tempo configuration in that file was validated with collector 0.167.0, Loki 3.7.11, and Tempo 3.1.2. Validate it again when you pin another release.

## New service defaults

When the user asks for a new service and does not name a version: Java 25, current Spring Boot 4 patch, the Spring Cloud train that supports that Boot line, JaCoCo 0.8.15 or newer, SpotBugs 4.10.5 or newer, springdoc 3.0.x, `spring-boot-starter-webmvc`, `@MockitoBean`. Maven Wrapper unless the user asks for Gradle. Temurin image tag equal to that Java major. Any already-declared Java 17+ and Boot 3.x or 4.x line stays as it is.

## Existing service

Keep the declared Java and Boot. Raise a plugin only when the build cannot read the class files, and say why. A greenfield default applied to a Java 17 / Boot 3 repository is a defect.
