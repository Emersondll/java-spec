# Maven POM Standard

> **Author:** Emerson Lima — [github.com/Emersondll](https://github.com/Emersondll)
>
> Shape of `pom.xml` for every microservice. Every version token is filled from `01-versions.md`.
> A repository that already has a parent and starters keeps them.

---

## 1. Parent POM

Every service inherits the Spring Boot parent. Do not override a version the parent already manages.

```xml
<parent>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-parent</artifactId>
    <!-- Replace BOOT_VERSION with the current patch of the project's Boot line. See 01-versions.md. Do not copy a stale patch from this file. -->
    <version>BOOT_VERSION</version>
    <relativePath/>
</parent>
```

---

## 2. Properties Block

`java.version` is the only compiler switch. The Boot parent maps it to the release. Take the number from `01-versions.md` for the project. Do not hardcode a release in the compiler plugin.

```xml
<properties>
    <!-- Replace every token from 01-versions.md. Do not leave the token, and do not reuse a number from an old copy of this file. -->
    <java.version>JAVA_VERSION</java.version>
    <spring-cloud.version>CLOUD_TRAIN</spring-cloud.version>
    <jacoco.version>JACOCO_VERSION</jacoco.version>
    <spotbugs.version>SPOTBUGS_VERSION</spotbugs.version>
    <springdoc.version>SPRINGDOC_VERSION</springdoc.version>
    <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
</properties>
```

---

## 3. Spring Cloud BOM

Declare in `<dependencyManagement>` so all Spring Cloud starters resolve the correct version automatically.

```xml
<dependencyManagement>
    <dependencies>
        <dependency>
            <groupId>org.springframework.cloud</groupId>
            <artifactId>spring-cloud-dependencies</artifactId>
            <version>${spring-cloud.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
    </dependencies>
</dependencyManagement>
```

---

## 4. Dependencies

### 4.1 Core — Always Present

| Dependency | GroupId | ArtifactId | Notes |
|---|---|---|---|
| Web | `org.springframework.boot` | `spring-boot-starter-webmvc` on Boot 4, `spring-boot-starter-web` on Boot 3 | REST layer |
| MongoDB | `org.springframework.boot` | `spring-boot-starter-data-mongodb` | For MongoDB projects — detect via `pom.xml` (see CLAUDE.md database section) |
| Security | `org.springframework.boot` | `spring-boot-starter-security` | GatewayAuthFilter |
| Validation | `org.springframework.boot` | `spring-boot-starter-validation` | Bean Validation (`@Valid`) |
| Actuator | `org.springframework.boot` | `spring-boot-starter-actuator` | Health, metrics, prometheus |
| Tracing | `io.micrometer` | `micrometer-tracing-bridge-otel` | OTLP tracing bridge |
| OTLP Exporter | `io.opentelemetry` | `opentelemetry-exporter-otlp` | Exports traces to Tempo |
| Prometheus | `io.micrometer` | `micrometer-registry-prometheus` | Metrics scraping |
| Lombok | `org.projectlombok` | `lombok` | `provided` scope — context-aware (see `06-quality.md`) |
| OpenAPI UI | `org.springdoc` | `springdoc-openapi-starter-webmvc-ui` | Serves static `openapi.yaml` |

```xml
<dependencies>
    <!-- Web -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-webmvc</artifactId>
    </dependency>

    <!-- MongoDB (for MongoDB projects — for JPA projects use spring-boot-starter-data-jpa instead) -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-data-mongodb</artifactId>
    </dependency>

    <!-- Security -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-security</artifactId>
    </dependency>

    <!-- Validation -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-validation</artifactId>
    </dependency>

    <!-- Actuator -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-actuator</artifactId>
    </dependency>

    <!-- Tracing bridge (OpenTelemetry) -->
    <dependency>
        <groupId>io.micrometer</groupId>
        <artifactId>micrometer-tracing-bridge-otel</artifactId>
    </dependency>

    <!-- OTLP exporter → Tempo -->
    <dependency>
        <groupId>io.opentelemetry</groupId>
        <artifactId>opentelemetry-exporter-otlp</artifactId>
    </dependency>

    <!-- Prometheus metrics -->
    <dependency>
        <groupId>io.micrometer</groupId>
        <artifactId>micrometer-registry-prometheus</artifactId>
    </dependency>

    <!-- Lombok — context-aware: @Slf4j always allowed; @Builder/@Data only if project already uses them (see 06-quality.md) -->
    <dependency>
        <groupId>org.projectlombok</groupId>
        <artifactId>lombok</artifactId>
        <scope>provided</scope>
    </dependency>

    <!-- Static OpenAPI / Swagger UI -->
    <dependency>
        <groupId>org.springdoc</groupId>
        <artifactId>springdoc-openapi-starter-webmvc-ui</artifactId>
        <version>${springdoc.version}</version>
    </dependency>
</dependencies>
```

### 4.2 JPA/Relational Alternative — Use Instead of MongoDB When `spring-boot-starter-data-jpa` Detected

```xml
<!-- JPA (for PostgreSQL/MySQL projects — replaces spring-boot-starter-data-mongodb) -->
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-data-jpa</artifactId>
</dependency>
<dependency>
    <groupId>org.postgresql</groupId>
    <artifactId>postgresql</artifactId>
    <scope>runtime</scope>
</dependency>
<!-- Flyway for schema migrations (required when ddl-auto: validate) -->
<dependency>
    <groupId>org.flywaydb</groupId>
    <artifactId>flyway-core</artifactId>
</dependency>
```

> For JPA test scope, use `spring-boot-starter-test` + `org.testcontainers:postgresql` (see `08-testing.md`).

### 4.3 Messaging — Add When Publishing or Consuming Events

```xml
<!-- RabbitMQ / SAGA events -->
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-amqp</artifactId>
</dependency>
```

### 4.4 Resilience — Add When Calling External Services

```xml
<!-- Circuit breaker — version managed by Spring Cloud BOM -->
<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-starter-circuitbreaker-resilience4j</artifactId>
</dependency>

<!-- Resilience4j Micrometer bridge for metrics -->
<dependency>
    <groupId>io.github.resilience4j</groupId>
    <artifactId>resilience4j-micrometer</artifactId>
</dependency>
```

### 4.5 Test Scope

```xml
<!-- Spring Boot test slice + JUnit 5 + Mockito -->
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-test</artifactId>
    <scope>test</scope>
</dependency>

<!-- Security test support (MockMvc with auth) -->
<dependency>
    <groupId>org.springframework.security</groupId>
    <artifactId>spring-security-test</artifactId>
    <scope>test</scope>
</dependency>

<!--
    Tests use Testcontainers (real MongoDB), not an embedded server.
    Boot 3 keeps Testcontainers 1.x. Boot 4 uses 2.x artifact and package names.
    See 01-versions.md.
-->
<dependency>
    <groupId>org.testcontainers</groupId>
    <artifactId>mongodb</artifactId>
    <scope>test</scope>
</dependency>
<dependency>
    <groupId>org.testcontainers</groupId>
    <artifactId>junit-jupiter</artifactId>
    <scope>test</scope>
</dependency>
```

> **Rule:** Repository slices and integration tests use Testcontainers of the same engine as production. Do not use an embedded MongoDB.

---

## 5. Maven Plugins

All plugins go inside `<build><plugins>`.

### 5.1 Compiler

Do not add `maven-compiler-plugin` with `<source>` and `<target>`. The Boot parent maps `java.version` to the release. A shared library that has no Boot parent sets `<release>` to that same `java.version` (`27-maven-advanced.md`).

### 5.2 maven-surefire-plugin (unit tests only)

Excludes integration test files so they don't run during `./mvnw test`.

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-surefire-plugin</artifactId>
    <configuration>
        <excludes>
            <exclude>**/*IntegrationTest.java</exclude>
            <exclude>**/*IT.java</exclude>
        </excludes>
    </configuration>
</plugin>
```

### 5.3 maven-failsafe-plugin (integration tests)

Runs `*IntegrationTest` and `*IT` classes during `./mvnw verify`.

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-failsafe-plugin</artifactId>
    <executions>
        <execution>
            <goals>
                <goal>integration-test</goal>
                <goal>verify</goal>
            </goals>
        </execution>
    </executions>
</plugin>
```

### 5.4 jacoco-maven-plugin (coverage gate 80%)

```xml
<plugin>
    <groupId>org.jacoco</groupId>
    <artifactId>jacoco-maven-plugin</artifactId>
    <version>${jacoco.version}</version>
    <executions>
        <execution>
            <id>prepare-agent</id>
            <goals>
                <goal>prepare-agent</goal>
            </goals>
        </execution>
        <execution>
            <id>report</id>
            <phase>test</phase>
            <goals>
                <goal>report</goal>
            </goals>
        </execution>
        <execution>
            <id>check</id>
            <goals>
                <goal>check</goal>
            </goals>
            <configuration>
                <rules>
                    <rule>
                        <element>CLASS</element>
                        <excludes>
                            <exclude>*Config</exclude>
                            <exclude>*Application</exclude>
                            <exclude>*Filter</exclude>
                        </excludes>
                        <limits>
                            <limit>
                                <counter>LINE</counter>
                                <value>COVEREDRATIO</value>
                                <minimum>0.80</minimum>
                            </limit>
                        </limits>
                    </rule>
                </rules>
            </configuration>
        </execution>
    </executions>
</plugin>
```

### 5.5 sonar-maven-plugin (optional — SonarQube)

```xml
<plugin>
    <groupId>org.sonarsource.scanner.maven</groupId>
    <artifactId>sonar-maven-plugin</artifactId>
    <!-- Set the current sonar-maven-plugin release. This file does not pin it. -->
</plugin>
```

Run with: `./mvnw sonar:sonar -Dsonar.token=${SONAR_TOKEN}`

### 5.6 spotbugs-maven-plugin

```xml
<plugin>
    <groupId>com.github.spotbugs</groupId>
    <artifactId>spotbugs-maven-plugin</artifactId>
    <version>${spotbugs.version}</version>
    <configuration>
        <effort>Max</effort>
        <threshold>Low</threshold>
        <failOnError>true</failOnError>
    </configuration>
    <executions>
        <execution>
            <goals>
                <goal>check</goal>
            </goals>
        </execution>
    </executions>
</plugin>
```

### 5.7 maven-checkstyle-plugin

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-checkstyle-plugin</artifactId>
    <version>3.3.1</version>
    <configuration>
        <configLocation>checkstyle.xml</configLocation>
        <failsOnError>true</failsOnError>
        <consoleOutput>true</consoleOutput>
    </configuration>
    <executions>
        <execution>
            <id>validate</id>
            <phase>validate</phase>
            <goals>
                <goal>check</goal>
            </goals>
        </execution>
    </executions>
</plugin>
```

---

## 6. Complete `pom.xml` — `user-service` Template

```xml
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0
             https://maven.apache.org/xsd/maven-4.0.0.xsd">

    <modelVersion>4.0.0</modelVersion>

    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>BOOT_VERSION</version>
        <relativePath/>
    </parent>

    <groupId>com.yourcompany</groupId>
    <artifactId>user-service</artifactId>
    <version>1.0.0-SNAPSHOT</version>
    <name>user-service</name>
    <description>Replace with the service purpose</description>

    <!-- ===== PROPERTIES ===== -->
    <properties>
        <!-- Tokens from 01-versions.md. Replace them. -->
        <java.version>JAVA_VERSION</java.version>
        <spring-cloud.version>CLOUD_TRAIN</spring-cloud.version>
        <jacoco.version>JACOCO_VERSION</jacoco.version>
        <spotbugs.version>SPOTBUGS_VERSION</spotbugs.version>
        <springdoc.version>SPRINGDOC_VERSION</springdoc.version>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
    </properties>

    <!-- ===== BOM MANAGEMENT ===== -->
    <dependencyManagement>
        <dependencies>
            <dependency>
                <groupId>org.springframework.cloud</groupId>
                <artifactId>spring-cloud-dependencies</artifactId>
                <version>${spring-cloud.version}</version>
                <type>pom</type>
                <scope>import</scope>
            </dependency>
        </dependencies>
    </dependencyManagement>

    <!-- ===== DEPENDENCIES ===== -->
    <dependencies>

        <!-- Core -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-webmvc</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-data-mongodb</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-security</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-validation</artifactId>
        </dependency>
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-actuator</artifactId>
        </dependency>

        <!-- Observability -->
        <dependency>
            <groupId>io.micrometer</groupId>
            <artifactId>micrometer-tracing-bridge-otel</artifactId>
        </dependency>
        <dependency>
            <groupId>io.opentelemetry</groupId>
            <artifactId>opentelemetry-exporter-otlp</artifactId>
        </dependency>
        <dependency>
            <groupId>io.micrometer</groupId>
            <artifactId>micrometer-registry-prometheus</artifactId>
        </dependency>

        <!-- Lombok, provided scope. @Slf4j is always allowed. Keep @Data, @Builder, and the rest only when the project already uses them. -->
        <dependency>
            <groupId>org.projectlombok</groupId>
            <artifactId>lombok</artifactId>
            <scope>provided</scope>
        </dependency>

        <!-- OpenAPI static file serving -->
        <dependency>
            <groupId>org.springdoc</groupId>
            <artifactId>springdoc-openapi-starter-webmvc-ui</artifactId>
            <version>${springdoc.version}</version>
        </dependency>

        <!-- Messaging (include if this service uses RabbitMQ) -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-amqp</artifactId>
        </dependency>

        <!-- Test -->
        <dependency>
            <groupId>org.springframework.boot</groupId>
            <artifactId>spring-boot-starter-test</artifactId>
            <scope>test</scope>
        </dependency>
        <dependency>
            <groupId>org.springframework.security</groupId>
            <artifactId>spring-security-test</artifactId>
            <scope>test</scope>
        </dependency>
        <dependency>
            <groupId>org.testcontainers</groupId>
            <artifactId>mongodb</artifactId>
            <scope>test</scope>
        </dependency>
        <dependency>
            <groupId>org.testcontainers</groupId>
            <artifactId>junit-jupiter</artifactId>
            <scope>test</scope>
        </dependency>

    </dependencies>

    <!-- ===== BUILD / PLUGINS ===== -->
    <build>
        <plugins>

            <!-- Unit tests (excludes integration tests). The compiler release is java.version. -->
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-surefire-plugin</artifactId>
                <configuration>
                    <excludes>
                        <exclude>**/*IntegrationTest.java</exclude>
                        <exclude>**/*IT.java</exclude>
                    </excludes>
                </configuration>
            </plugin>

            <!-- Integration tests (runs on ./mvnw verify) -->
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-failsafe-plugin</artifactId>
                <executions>
                    <execution>
                        <goals>
                            <goal>integration-test</goal>
                            <goal>verify</goal>
                        </goals>
                    </execution>
                </executions>
            </plugin>

            <!-- JaCoCo coverage gate — 80% minimum -->
            <plugin>
                <groupId>org.jacoco</groupId>
                <artifactId>jacoco-maven-plugin</artifactId>
                <version>${jacoco.version}</version>
                <executions>
                    <execution>
                        <id>prepare-agent</id>
                        <goals>
                            <goal>prepare-agent</goal>
                        </goals>
                    </execution>
                    <execution>
                        <id>report</id>
                        <phase>test</phase>
                        <goals>
                            <goal>report</goal>
                        </goals>
                    </execution>
                    <execution>
                        <id>check</id>
                        <goals>
                            <goal>check</goal>
                        </goals>
                        <configuration>
                            <rules>
                                <rule>
                                    <element>CLASS</element>
                                    <excludes>
                                        <exclude>*Config</exclude>
                                        <exclude>*Application</exclude>
                                        <exclude>*Filter</exclude>
                                    </excludes>
                                    <limits>
                                        <limit>
                                            <counter>LINE</counter>
                                            <value>COVEREDRATIO</value>
                                            <minimum>0.80</minimum>
                                        </limit>
                                    </limits>
                                </rule>
                            </rules>
                        </configuration>
                    </execution>
                </executions>
            </plugin>

            <!-- SpotBugs static analysis -->
            <plugin>
                <groupId>com.github.spotbugs</groupId>
                <artifactId>spotbugs-maven-plugin</artifactId>
                <version>${spotbugs.version}</version>
                <configuration>
                    <effort>Max</effort>
                    <threshold>Low</threshold>
                    <failOnError>true</failOnError>
                </configuration>
                <executions>
                    <execution>
                        <goals>
                            <goal>check</goal>
                        </goals>
                    </execution>
                </executions>
            </plugin>

            <!-- Checkstyle -->
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-checkstyle-plugin</artifactId>
                <version>3.3.1</version>
                <configuration>
                    <configLocation>checkstyle.xml</configLocation>
                    <failsOnError>true</failsOnError>
                    <consoleOutput>true</consoleOutput>
                </configuration>
                <executions>
                    <execution>
                        <id>validate</id>
                        <phase>validate</phase>
                        <goals>
                            <goal>check</goal>
                        </goals>
                    </execution>
                </executions>
            </plugin>

            <!-- SonarQube (optional — run manually with -Dsonar.token=...) -->
            <plugin>
                <groupId>org.sonarsource.scanner.maven</groupId>
                <artifactId>sonar-maven-plugin</artifactId>
                <!-- Set the current sonar-maven-plugin release. This file does not pin it. -->
            </plugin>

        </plugins>
    </build>

</project>
```

---

## 7. Key Commands

| Command | Effect |
|---|---|
| `./mvnw test` | Unit tests only (excludes `*IT`, `*IntegrationTest`) |
| `./mvnw verify` | Unit + integration tests + JaCoCo gate + SpotBugs + Checkstyle |
| `./mvnw jacoco:report` | Generate HTML coverage report in `target/site/jacoco/` |
| `./mvnw sonar:sonar -Dsonar.token=<token>` | Push coverage + analysis to SonarQube |
| `./mvnw spotbugs:gui` | Open SpotBugs GUI to review findings |

---

## 8. Per-Service Checklist

- [ ] Parent is the Boot line from `01-versions.md` (`BOOT_VERSION` in the sample is a token)
- [ ] `spring-cloud.version` matches that Boot line
- [ ] Spring Cloud BOM in `<dependencyManagement>`
- [ ] No manually pinned Spring Boot starter versions (managed by parent)
- [ ] Web starter is `spring-boot-starter-webmvc` on Boot 4 and `spring-boot-starter-web` on Boot 3
- [ ] Lombok in `provided` scope only
- [ ] JaCoCo version supports the project's class-file level (`jacoco.version`)
- [ ] SpotBugs version supports the project's class-file level (`spotbugs.version`)
- [ ] Surefire excludes `*IntegrationTest` and `*IT`
- [ ] Failsafe runs integration tests on `./mvnw verify`
- [ ] SpotBugs with `effort=Max` and `failOnError=true`
- [ ] Checkstyle runs at `validate` phase
- [ ] `./mvnw verify` is green before any commit
- [ ] `spring-boot-starter-amqp` added only if service publishes/consumes events
- [ ] TestContainers used for `@SpringBootTest` integration tests

---

*Maintained by [Emerson Lima](https://github.com/Emersondll)*
