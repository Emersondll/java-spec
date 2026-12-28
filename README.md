# java-spec

Back-end standard for Java 17 or newer and Spring Boot 3 or 4, on Maven or Gradle. Maintainer: Emerson Lima — https://github.com/Emersondll

The repository has four parts:

| Part | What it is | Where |
|---|---|---|
| Specification | The rules, with examples, one topic per file | `references/` |
| Skill `java-spec` | Tells a coding agent which rules apply and which files to open | `SKILL.md` |
| Agent `java-spec-engineer` | Does the work in any project: detects the stack, applies the skill, verifies, reports | `agents/java-spec-engineer.md` |
| Athena (optional) | 18-agent team from requirements to release, using `java-spec` for the back end | `athena/` ([guide in Portuguese](athena/README.md)) |

It works with Claude Code, Cursor, and tools that read `.claude/` or `.agents/`.

## Install

You need `git` and `bash`.

```bash
git clone git@github.com:Emersondll/java-spec.git
cd java-spec
./install.sh            # java-spec only
./install.sh --athena   # java-spec + Athena (18 agents)
```

This installs into `~/.claude`, so every project of this user can use them. Start a new session afterwards.

| Command | Result |
|---|---|
| `./install.sh` | `java-spec` for all your projects, in `~/.claude` |
| `./install.sh --athena` | `java-spec` + Athena for all your projects, in `~/.claude` |
| `./install.sh --project ~/code/orders` | For one repository, in its `.claude`. Commit that folder to share it with the team |
| `./install.sh --dir .agents` | Installs into `.agents` instead of `.claude` (combine with `--project` or `--athena`) |
| `./install.sh --link` | Links to this clone instead of copying. A `git pull` here updates the install |
| `./install.sh --uninstall` | Removes `java-spec`. Add `--athena` to remove only Athena and keep `java-spec` |

Use `--project` for cloud agents and CI, which do not see your home folder. Do not combine it with `--link` when you commit the folder, because the link only works on your machine.

Without `bash`, copy `SKILL.md`, `README.md`, `LICENSE`, `references/`, and `scripts/` into `<target>/.claude/skills/java-spec/`, and `agents/java-spec-engineer.md` into `<target>/.claude/agents/`. The folder must be called `java-spec`.

For an application that imports a skill as a file, use `java-spec.skill`. It is a zip of the same content.

## Use

Open your Java project, not this repository, and ask.

### With the agent

Name the agent when you want it to take the whole task:

```text
Use the java-spec-engineer agent to add an endpoint that cancels an order.
Use the java-spec-engineer agent to review this branch. Do not change anything.
Use the java-spec-engineer agent to refactor OrderService without changing its behavior.
Use the java-spec-engineer agent to create a customer service with PostgreSQL and Gradle.
```

It reads the skill, detects the Java and Boot versions, the build tool, the database, and the style of the project, and keeps them. It does not upgrade a version or add a component you did not ask for. It asks before changing a contract that has consumers, and commits only when you ask. At the end it reports what changed, which rules decided it, and what it could not verify.

### With the skill only

The skill loads by itself when the task is about Spring Boot. To call it directly, type `/java-spec` followed by the request:

```text
/java-spec generate openapi.yaml from the controllers
/java-spec raise the test coverage of PaymentService
```

Use the skill for a small change inside the current conversation. Use the agent for a longer task, because it works in its own context.

### By a person

Start with `references/02-rules.md`, the one-page rules. Then open the topic file you need from the table in Topics.

## Tests and coverage

The standard covers how to write the tests and how much they must cover. Ask for them like this:

```text
Use the java-spec-engineer agent to create the missing tests for OrderService and reach the coverage targets.
Use the java-spec-engineer agent to add an end-to-end test for the payment flow.
/java-spec report the coverage per layer and list what is missing. Do not change code.
```

| Target | Minimum | Checked by |
|---|---|---|
| Lines, whole project | 80% | The build |
| Lines, each service | 90% | The build |
| Lines, each controller | 70% | The build |
| Lines, custom repository queries | 60% | Review of the report |
| Branches, domain and service code you change | 70% | Review of the report |
| Mutation score (PIT), domain and services | 70% on a new service. On an existing one it must not fall | PIT |

"The build" means `./mvnw verify` or `./gradlew check` fails below the number. This works only after the project has the JaCoCo configuration from `references/25-maven.md` or `references/26-gradle.md`. Ask the agent to add it when it is missing.

Unit tests need nothing but the JDK. Repository, broker, and end-to-end tests use Testcontainers, so they need Docker. Without Docker, the agent runs the unit tests and reports what it skipped.

## Secrets and keys

The agent watches for passwords, tokens, API keys, and private keys in every task. When it finds one, it:

1. Reports the file, the line, and the kind, and never the value.
2. In a file it is changing, replaces the value with an environment variable that has no default. In other files, it reports the fix and leaves the file alone.
3. Refuses to commit a file that contains a secret.
4. Lists the variables you must set before the deploy, and the credentials you must replace at the provider.

It does not rotate a credential or rewrite Git history. That is your decision. To check and fix a whole project:

```text
Use the java-spec-engineer agent to find and fix hardcoded secrets and weak cryptography in this project.
```

## Audit script

`scripts/audit_java.py` checks the mechanical rules: field injection, wildcard imports, method and class length, missing JavaDoc, mixed YAML and properties, hardcoded secrets, weak cryptography, and others. It never prints the value of a secret. It needs two Python packages:

```bash
python3 -m venv .venv
.venv/bin/pip install tree-sitter tree-sitter-java
.venv/bin/python scripts/audit_java.py /path/to/project
```

Exit code 0 is clean and 1 means violations. It does not replace `./mvnw verify` or `./gradlew check`.

The rules require `@author Emerson Lima` on public types. To use the standard under another name, change it in `SKILL.md`, `references/`, and `scripts/audit_java.py`.

## Scope

In scope: Spring MVC, Security, Data, Cloud, validation, Actuator, PostgreSQL, MySQL, MongoDB, Redis, RabbitMQ, Docker, tests, quality tools, and observability. WebFlux, Batch, Spring Integration, Kafka, Liquibase, Keycloak, and Helm are covered for a service that already has them, or for a task that asks for them.

Out of scope: Quarkus, Micronaut, Jakarta EE application servers, and front-end work.

## Layout

```
java-spec/
├── SKILL.md                    contract and router
├── agents/
│   └── java-spec-engineer.md   agent for any project
├── athena/                     optional 18-agent team (README, agents, skills)
├── references/
│   ├── 00-index.md … 39-refactor-checklist.md
│   └── workflows/              procedures, step by step
├── scripts/
│   └── audit_java.py           mechanical checks
├── install.sh                  installs the skill and the agent
├── package.py                  rebuilds java-spec.skill
└── java-spec.skill             the package, as one file
```

When two files disagree, `SKILL.md` wins for behavior and `references/01-versions.md` wins for versions. `references/workflows/practices.md` never overrides a numbered reference.

## Topics

The full list, one line per file, is `references/00-index.md`. By need:

| You want to | Open in `references/` |
|---|---|
| Know the rules in one page | `02-rules.md` |
| Choose a Java, Boot, or plugin version | `01-versions.md` |
| Create a service or an endpoint | `04-architecture.md`, `workflows/rest.md`, `19-errors.md` |
| Write tests | `workflows/run-tests.md`, `08-testing.md`, `37-more-tests.md` |
| Refactor | `workflows/refactor.md`, `39-refactor-checklist.md` |
| Generate the OpenAPI document | `workflows/generate-openapi.md` |
| Work with a database | `22-mongodb.md`, `23-jpa.md`, `33-data.md` |
| Send or consume messages | `20-rabbitmq.md`, `34-messaging.md` |
| Secure an API | `18-security.md`, `35-identity.md` |
| Handle passwords, tokens, and keys | `workflows/secrets.md` |
| Build, package, and deploy | `25-maven.md`, `26-gradle.md`, `11-docker.md`, `31-cicd.md` |
| Observe it in production | `32-logging.md`, `10-observability.md`, `12-otel.md` |

## Change the specification

1. Edit the topic file. Put version numbers only in `references/01-versions.md`.
2. If you add a file, list it in the router of `SKILL.md` and in `references/00-index.md`.
3. Run `python3 package.py` to rebuild `java-spec.skill`.
4. Run `./install.sh` again, unless you installed with `--link`.

## License

Apache 2.0. See `LICENSE`.
