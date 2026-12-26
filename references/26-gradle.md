# Gradle build — Java 17+ and Spring Boot

Maven and Gradle are both valid. Detect the build from the repository root. Keep that tool. Do not migrate unless the user asks (`36-scenarios.md`).

A new service with no build named uses Maven. If the user asks for Gradle, use the Kotlin DSL. If the repository already has `build.gradle`, stay on Groovy. Do not add a `.kts` file beside a Groovy build, and do not add `pom.xml` beside Gradle.

Versions, starters, JaCoCo, and SpotBugs come from `01-versions.md`. A sample below writes `BOOT_VERSION` or `JAVA_VERSION` on purpose. Replace it with the project's value. Do not treat a number in this file as the current patch.

## Which files exist

| File | Role |
|---|---|
| `settings.gradle.kts` or `settings.gradle` | Root name, included projects, catalog, plugin repositories |
| `build.gradle.kts` or `build.gradle` | Plugins, dependencies, tasks. One DSL per repository |
| `gradle.properties` | Toolchain and Gradle runtime flags that are not secrets |
| `gradle/libs.versions.toml` | Version catalog, when the build uses one |
| `gradle/wrapper/` | Wrapper jar and properties. Commit them |

Commit the wrapper. CI and Docker call `./gradlew`, never a system Gradle.

Single module:

```kotlin
// settings.gradle.kts
rootProject.name = "service-name"
```

Do not add `include(...)` until there is a second project.

## Plugins and toolchain

Kotlin DSL, new Gradle service:

```kotlin
plugins {
    java
    id("org.springframework.boot") version "BOOT_VERSION"
    id("io.spring.dependency-management") version "DEPENDENCY_MANAGEMENT_VERSION"
}

java {
    toolchain {
        languageVersion = JavaLanguageVersion.of(JAVA_VERSION) // 17 or newer
    }
}
```

`BOOT_VERSION` is the Boot version the repository already uses, or the current patch of the line the matrix names for a new service. The dependency-management plugin version is the one that matches that Boot line. Confirm it. Do not freeze an old patch copied from this file.

Boot 3 uses `spring-boot-starter-web`. Boot 4 uses `spring-boot-starter-webmvc`. Test starters follow the matrix. `@MockitoBean` from Boot 3.4 upward. `@MockBean` only before that.

Groovy DSL uses the same plugin ids and the same dependency coordinates, with Groovy syntax (`id 'org.springframework.boot' version 'BOOT_VERSION'`). Edit the Groovy file in place.

## Version catalog

Use `gradle/libs.versions.toml` when the build already has one, or when a new multi-project build needs one shared version list. A single-module service may declare versions in the plugins block and the matrix. Do not create a catalog that nothing references.

```toml
[versions]
java = "JAVA_VERSION"
boot = "BOOT_VERSION"
dependencyManagement = "DEPENDENCY_MANAGEMENT_VERSION"
springCloud = "CLOUD_TRAIN"

[libraries]
spring-cloud-bom = { module = "org.springframework.cloud:spring-cloud-dependencies", version.ref = "springCloud" }

[plugins]
spring-boot = { id = "org.springframework.boot", version.ref = "boot" }
dependency-management = { id = "io.spring.dependency-management", version.ref = "dependencyManagement" }
```

```kotlin
plugins {
    alias(libs.plugins.spring.boot)
    alias(libs.plugins.dependency.management)
}
```

## Dependency management

Import the Spring Cloud BOM that matches the Boot line. Do not pin a Boot starter version the plugin already manages.

```kotlin
dependencyManagement {
    imports {
        mavenBom("org.springframework.cloud:spring-cloud-dependencies:CLOUD_TRAIN")
    }
}
```

A constraint is for a CVE or a conflict the BOM does not close. Say why in a comment. Do not add a constraint that fights the Boot BOM without that reason.

```kotlin
dependencies {
    constraints {
        implementation("group:module") {
            version {
                strictly("FIXED")
            }
            because("CVE-XXXX-YYYY")
        }
    }
}
```

Exclude a transitive dependency only when it collides, and comment the reason. Scopes match Maven: `implementation`, `compileOnly` (Lombok), `runtimeOnly` (the JDBC driver), `testImplementation`, `annotationProcessor`.

Lombok: `compileOnly` and `annotationProcessor`. `@Slf4j` is always allowed. Keep `@Data`, `@Builder`, and the rest only when the project already uses them.

## Multi-project

Only when the repository is already multi-project, or the user asks to split it.

```kotlin
// settings.gradle.kts
rootProject.name = "system"
include("service-a", "service-b")
```

The root applies the Boot plugin with `apply false`. Each service applies it. Services depend on a shared module with `implementation(project(":shared"))`. Do not make services depend on each other's internals. One database per service still holds.

## Source sets and tasks

The default `main` and `test` source sets are enough for a service. Add a source set only for a real split, such as generated sources the build already produces. Do not add an empty source set.

Register a task only when a command will call it. A task with no action is unused and must not be added.

```kotlin
tasks.named<Test>("test") {
    useJUnitPlatform {
        excludeTags("e2e")
    }
}
```

`compileJava`, `test`, `check`, and `bootJar` are the tasks that matter. `bootRun` is local. `bootBuildImage` is not the default; the image is the Dockerfile in `11-docker.md` unless the user asks for buildpacks.

## Test suites

Separate unit, integration, and e2e. Integration and e2e use Testcontainers when Docker is available.

```kotlin
testing {
    suites {
        val test by getting(JvmTestSuite::class) {
            useJUnitJupiter()
        }
        val integrationTest by registering(JvmTestSuite::class) {
            dependencies {
                implementation(project())
            }
            targets.all {
                testTask.configure {
                    shouldRunAfter(test)
                }
            }
        }
    }
}

tasks.check {
    dependsOn(testing.suites.named("integrationTest"))
}
```

Tag end-to-end tests `e2e`. They hit the real port, the real database, and the broker the service uses. Without Docker, `./gradlew check -PskipE2e` runs the unit suite and the report says the e2e gate was not run. CI does not set `skipE2e` unless the job has no Docker, and then the job says so. Do not use H2 or an embedded MongoDB as a stand-in.

Gradle TestKit tests a convention plugin in `build-logic` or `buildSrc`. Do not use TestKit to test the application.

## JaCoCo, PIT, SpotBugs

`./gradlew check` is the gate before a commit, the same floors as `08-testing.md`.

- JaCoCo `toolVersion` is the matrix floor for the project's Java major. The gate, with the `jacoco` plugin applied:

```kotlin
val notMeasured = listOf("**/*Config.class", "**/*Application.class", "**/*Filter.class")

tasks.withType<JacocoReportBase>().configureEach {
    classDirectories.setFrom(sourceSets.main.get().output.classesDirs.asFileTree.matching { exclude(notMeasured) })
}

tasks.jacocoTestCoverageVerification {
    dependsOn(tasks.test)
    violationRules {
        rule { limit { counter = "LINE"; minimum = "0.80".toBigDecimal() } }
        rule {
            element = "CLASS"
            includes = listOf("*Service", "*ServiceImpl")
            limit { counter = "LINE"; minimum = "0.90".toBigDecimal() }
        }
        rule {
            element = "CLASS"
            includes = listOf("*Controller")
            limit { counter = "LINE"; minimum = "0.70".toBigDecimal() }
        }
    }
}

tasks.check { dependsOn(tasks.jacocoTestCoverageVerification) }
```

- PIT (`info.solidsoft.pitest` or the current PIT Gradle plugin) on domain and service packages. New services hold 70% mutation score. Do not lower the score of a class you touch.
- SpotBugs uses an engine from the matrix. Do not pin 4.8.3.1.

## Convention plugins

A `build-logic` included build, or `buildSrc`, holds convention plugins when more than one service repeats the same plugins and gates. A single service does not get a convention plugin. The plugin applies Java, the Boot plugin, JaCoCo, and the test suite. It does not contain business code.

## Cache, locking, verification

`gradle.properties` for a new Gradle service:

```properties
org.gradle.caching=true
org.gradle.parallel=true
```

Enable the configuration cache only after `./gradlew check --configuration-cache` succeeds. Do not turn it on during an unrelated change in a build that has not been proven with it.

```properties
org.gradle.configuration-cache=true
```

Dependency locking (`lockAllConfigurations()`, then `./gradlew dependencies --write-locks`) when the repository already commits lockfiles, or when the user asks for a locked build. Commit the lockfiles. A catalog that already pins versions does not also need locks unless the user asks for both.

Dependency verification (`gradle/verification-metadata.xml`, written with `--write-verification-metadata`) when the repository already verifies artifacts, or when the user asks. Do not add it as a drive-by. Failed verification means the artifact changed. Do not delete the metadata to make the build pass.

## Docker

The builder image is `eclipse-temurin:${JAVA_MAJOR}-jdk` and the runtime image is the matching JRE, as in `11-docker.md`. Copy `gradlew`, `gradle/wrapper`, `settings.gradle.kts`, and the build file. Run `./gradlew bootJar -x test`.

## What not to do

- Do not mix Groovy and Kotlin DSL in one repository.
- Do not hardcode a Java 26 toolchain on a Java 17 or 21 project.
- Do not let the default `test` task run e2e tests.
- Do not copy `BOOT_VERSION` into the file as text. Replace it.
