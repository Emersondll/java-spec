# Make the service RESTful

Use this flow when the user asks to make a project RESTful or to replace RPC-style endpoints. Keep the packages and types the project already has. Do not add a pattern (strategy, factory, specification, generic CRUD base, extra port) that the project does not already use. Do not add a class that no method calls.

The target is a resource-oriented API: nouns in the path, the HTTP method as the verb, the right status code, and a representation that is not the persistence entity. Do not add hypermedia links. After the mappings change, run `generate-openapi.md` and apply JavaDoc to every public type and method you touched.

Read `../04-architecture.md` for the layer shape, `../17-openapi.md` for the contract, `../19-errors.md` for errors, `../21-pagination.md` for lists, and `../28-idempotency.md` for unsafe creates. Keep the build, the Java level, and Lombok as they already are.

## What "done" looks like

| Concern | Shape |
|---|---|
| Path | `/api/v1/{resources}` plural noun. A child is `/api/v1/orders/{orderId}/items` |
| Verb | GET read, POST create, PUT replace, PATCH partial update, DELETE remove |
| Success | 201 + `Location` on create, 200 on read and update, 204 on delete |
| Failure | The error envelope. 400, 401, 403, 404, 405, 409, 415, 500 each keep their status |
| Body | A record. The service never returns an entity |
| List | `PageResponse<T>` with a bounded page size |
| Create that the client may retry | `Idempotency-Key` |
| Contract | The style the project already uses: annotations or `openapi.yaml`, not both |

These paths are not REST and get rewritten: `/getUser`, `/createOrder`, `/doPayment`, a POST that only reads, a GET with a body, a verb in the path.

## SOLID, applied here

- **Single responsibility.** The controller maps HTTP and nothing else. The service owns the use case. The repository talks to the database. A mapper maps one representation. One controller per resource. A class that creates, bills, and notifies is split by reason to change.
- **Open/closed.** A new resource is a new controller and service. Do not grow a god controller with another `if`.
- **Liskov.** A domain exception subtype still maps to the same envelope. A response record does not drop a field the contract promised.
- **Interface segregation.** A port has the methods its caller uses. Do not add a method "for later".
- **Dependency inversion.** Constructor injection. The service depends on a repository interface, not on a concrete client class. Field injection is not allowed.

In a layered project, the service class is the use case. Do not invent an interface for every service. In a hexagonal project (`../05-hexagonal.md`), the port is the interface and the adapter implements it. Match the layout the repository already has.

## DRY, KISS, and the others

- **DRY.** Reuse the error handler, the pagination type, and a message that two types already share. Do not create `AppConstants`, a mapper, or a helper for one call site.
- **KISS.** The simplest shape that meets the table above. No base controller.
- A controller calls the existing service. It does not extend another controller.

## Procedure

1. List every endpoint: method, path, request type, response type, status codes, and where the business rule sits today.
2. Draw the resource model. Name the noun. Mark RPC endpoints that must change. A path change is a contract change: put it in its own commit and say so.
3. Give each resource one controller. Move branches and calculations into the service. Leave validation annotations on the request record.
4. Introduce a request record and a response record only for the endpoint you are changing. Map them in the service method. Do not add a mapper class for one method. Stop returning entities.
5. Apply the status table, pagination on collections, and the idempotency key on creates the client may send twice.
6. Point every failure at the central handler. Do not catch `Exception` in the controller to build a private error body.
7. Run `generate-openapi.md`. Apply JavaDoc on every public type and method this change added or edited.
8. Cover each moved endpoint with a slice test: success status, one failure status, and the envelope code.
9. Run `./mvnw verify` or `./gradlew check`, including `javadoc`.

## Smells to remove

- Business `if` in the controller
- A repository call from the controller
- The same status mapping copied in several controllers
- A DTO that is a copy of the entity including the password or an internal flag
- A log of an email, name, or token (`../32-logging.md`)
- A new interface, factory, or generic CRUD layer that only one type uses
