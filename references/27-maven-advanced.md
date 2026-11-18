# Maven beyond a single POM

`25-maven.md` is the single-module service. This file covers the rest. Numbers still come from `01-versions.md`. `BOOT_VERSION` in an example is a token, not a patch to copy.

## Wrapper

Commit `.mvn/wrapper` and `mvnw`. CI and Docker call `./mvnw`, never a system `mvn`.

## Parent, BOM, scopes, exclusions

A service parent is `spring-boot-starter-parent` at `BOOT_VERSION`. A multi-module reactor may put that parent on the root and leave children with a relative parent. Do not override a version the parent manages unless a CVE forces it, and then comment the CVE id.

Scopes:

| Scope | Use |
|---|---|
| compile (default) | The service calls it in `src/main` |
| provided | Lombok, and APIs the runtime already has |
| runtime | JDBC driver |
| test | Testcontainers, AssertJ if not already in the test starter |
| import | A BOM inside `dependencyManagement` |

Exclude a transitive dependency only to remove a real collision. Comment the reason. Do not exclude `spring-boot-starter-logging` to swap a logger unless the project already did.

## Profiles

Maven profiles select plugins or modules. They are not Spring profiles.

- `ci` can bind the quality plugins that a laptop skips. Do not hide failing tests in a profile that CI never runs.
- Do not put secrets in a profile. Secrets come from the environment (`31-cicd.md`).

Spring `application-{profile}.yml` is unrelated. Do not name a Maven profile `prod` and expect it to set `SPRING_PROFILES_ACTIVE`.

## Compiler

The Boot parent maps `java.version` to the release. Set the compiler plugin explicitly only when the build does not use the Boot parent (a shared library module):

```xml
<plugin>
    <groupId>org.apache.maven.plugins</groupId>
    <artifactId>maven-compiler-plugin</artifactId>
    <configuration>
        <release>JAVA_VERSION</release>
    </configuration>
</plugin>
```

`JAVA_VERSION` is 17 or newer and matches the module. Do not set `source` and `target` to a different number than `release`.

## Multi-module

Use a reactor when the repository already has several deployable services or a shared library, or when the user asks to split one. Do not create empty modules.

```
root/pom.xml          packaging pom, modules listed
service-a/pom.xml     packaging jar, Boot parent or the root
service-b/pom.xml
shared/pom.xml        no Boot plugin unless it is a service
```

```xml
<modules>
    <module>shared</module>
    <module>service-a</module>
</modules>
```

Each service keeps its own database, its own `application.yml`, and its own Dockerfile. `shared` contains code both services call. It does not contain a `@SpringBootApplication`. Dependency versions live in the root `dependencyManagement`. Children do not repeat them.

`./mvnw verify -pl service-a -am` builds that service and what it needs.

## Enforcer

Add the enforcer plugin when the build should fail on drift. A new multi-module reactor gets it. A single module gets it when the user asks or the POM already has it.

Require Maven 3.9 or newer, require Java `JAVA_VERSION` or newer, ban duplicate classes on the classpath, and fail dependency convergence. Do not ban a dependency the Boot parent requires.

`./mvnw enforcer:enforce` runs in `validate`.

## Reproducible build

Set `project.build.outputTimestamp` to a fixed source-date value the release commit records, so two builds of the same commit produce the same jar timestamps. Do not set it to the wall clock in CI.

Commit the wrapper. CI checks out the commit and runs `./mvnw -B verify` with no snapshot repository added for a release. A `SNAPSHOT` dependency is not a release.

## Surefire, Failsafe, quality

Surefire runs unit tests and excludes `*IT` and `*IntegrationTest`. Failsafe runs those on `verify`. e2e tests are tagged `e2e` and run in Failsafe. JaCoCo, Checkstyle, SpotBugs, and Sonar stay as `25-maven.md` and `08-testing.md` describe.

PMD runs beside Checkstyle when the POM already has it, or when the user asks for a second static pass. Do not add PMD and then ignore its failures. A new service that already has Checkstyle and SpotBugs does not also need PMD unless the user asks.

## Commands

| Command | Effect |
|---|---|
| `./mvnw test` | Unit tests |
| `./mvnw verify` | Unit, integration, JaCoCo, the quality plugins that are bound |
| `./mvnw -pl service-a -am verify` | One module and its dependencies |
| `./mvnw enforcer:enforce` | Version and convergence rules |

`./mvnw verify` is green before a commit. Never commit to `main`.
