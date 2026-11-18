# Generate the OpenAPI document

Produce the OpenAPI document from the endpoints that exist. Do not add an operation, schema, or response that the code does not implement. Do not add a class whose only job is to hold an empty OpenAPI bean.

JavaDoc on the controller and on each mapping method is required and is written in the same change. The JavaDoc describes the method. The OpenAPI document describes the HTTP contract. Do not copy one into the other.

## Where the file goes

`src/main/resources/static/openapi.yaml`

If the repository already stores the document somewhere else, update that file and do not add a second one.

## Which input to use

Read the controllers.

- The project already has `@Operation`, `@ApiResponse`, `@Schema`, or `@Tag`: those annotations are the input. Generate the file from them. Do not also hand-write a different contract.
- The project has no such annotations: write `openapi.yaml` from the mappings, records, and status codes in the code. Do not add the annotations unless the user asks for them.
- The project already has both a file and annotations for the same operation: keep the one the last commit treated as source, delete the drift, and say which one you kept.

## Steps

1. List every `@RequestMapping`, `@GetMapping`, `@PostMapping`, `@PutMapping`, `@PatchMapping`, and `@DeleteMapping` under `src/main/java`. Record the path, verb, request record, response record, and status code from the method and from `GlobalExceptionHandler`.
2. Write JavaDoc on each of those types and methods if it is missing: purpose, `@param`, `@return`, `@throws`, `@author Emerson Lima` on the type. A comment that repeats the method name is not JavaDoc.
3. Write OpenAPI 3.0.3 for that list only. `../17-openapi.md` is the field shape, not a catalog of paths. Do not copy a path from it. Each operation has `operationId`, a one-line `summary`, the parameters, the request body when the method has one, and every status the method or the handler can return. Schemas `$ref` the records. Include the error envelope from `../19-errors.md`, pagination from `../21-pagination.md`, and `Idempotency-Key` only on the creates that already require it.
4. Point Swagger UI at the file when the project serves a static document:

```yaml
springdoc:
  api-docs:
    enabled: false
  swagger-ui:
    url: /openapi.yaml
```

When annotations are the source, leave `api-docs` enabled and add the generator below instead of this block.

5. Check the file. Every `paths` entry matches a mapping. Every mapping appears once. No example contains a password, a token, or a real personal value.

## Generator

Use this only when annotations are the source. The plugin version is the springdoc version from `../01-versions.md`. The application under test must be the service itself, not a new module.

Maven, in the existing `pom.xml`:

```xml
<plugin>
    <groupId>org.springdoc</groupId>
    <artifactId>springdoc-openapi-maven-plugin</artifactId>
    <version>${springdoc.version}</version>
    <executions>
        <execution>
            <id>generate-openapi</id>
            <phase>integration-test</phase>
            <goals>
                <goal>generate</goal>
            </goals>
        </execution>
    </executions>
    <configuration>
        <apiDocsUrl>http://localhost:8080/v3/api-docs.yaml</apiDocsUrl>
        <outputDir>${project.basedir}/src/main/resources/static</outputDir>
        <outputFileName>openapi.yaml</outputFileName>
    </configuration>
</plugin>
```

Gradle, in the existing build file, runs the same fetch after the application is up in the integration-test task and writes `src/main/resources/static/openapi.yaml`. Do not add a second Gradle project to host the plugin.

Run `./mvnw verify` or `./gradlew check`. If the generator cannot start the application, write the yaml from the inventory in step 1 and report that the plugin did not run.

## Do not add

- A controller, filter, or `OpenAPI` `@Bean` with no mapping and no required metadata
- A path that no controller implements
- A second document in JSON beside the yaml
- An example that logs or embeds personal data
