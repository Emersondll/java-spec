# OpenAPI contract shape

> **Maintainer:** Emerson Lima — [github.com/Emersondll](https://github.com/Emersondll)

This file describes the shape of the contract. It is not a list of endpoints. Do not copy paths, tags, or schemas from an old sample into a service. `workflows/generate-openapi.md` inventories the controllers that exist and writes `src/main/resources/static/openapi.yaml` from that inventory.

## One source of truth

- If the project already has OpenAPI annotations, they are the generator input. Do not also hand-maintain a second description of the same operation.
- If the project has no annotations, write `openapi.yaml` from the real mappings and do not add annotations.
- springdoc's major comes from `01-versions.md`.
- Bean Validation on the request record stays. It is input checking, not a second contract.

When the YAML file is the document springdoc serves, point Swagger UI at it and do not let a generated document override it:

```yaml
springdoc:
  swagger-ui:
    path: /swagger-ui.html
    url: /openapi.yaml
  api-docs:
    enabled: false
```

When annotations are the generator input, leave `api-docs.enabled` at the default and do not set `swagger-ui.url`.

## Document shape

```yaml
openapi: 3.0.3
info:
  title: The service's real name
  version: 1.0.0
  contact:
    name: Emerson Lima
    url: https://github.com/Emersondll
servers:
  - url: http://localhost:8080
paths: {}
components:
  schemas: {}
```

`paths` contains only operations the controllers implement. A path with no mapping is a defect.

## Error schema

Every error response uses `application/problem+json` and the members in `19-errors.md`.

```yaml
components:
  schemas:
    ErrorResponse:
      type: object
      required: [type, title, status, detail, instance, code, timestamp]
      properties:
        type: { type: string, format: uri }
        title: { type: string }
        status: { type: integer }
        detail: { type: string }
        instance: { type: string, format: uri }
        code: { type: string }
        timestamp: { type: string, format: date-time }
        traceId: { type: string }
```

## Status codes

| Status | When |
|---|---|
| 200 | GET, or a PUT/PATCH that returns the resource |
| 201 | POST that creates a resource. `Location` header required |
| 204 | DELETE, or a mutation with no body |
| 400 | Validation or unreadable body. Code `VALIDATION_ERROR` |
| 401 | Missing or invalid credentials. Code `UNAUTHORIZED` |
| 403 | Authenticated but not allowed, including IDOR. Code `FORBIDDEN` |
| 404 | Missing resource or route. Code `RESOURCE_NOT_FOUND` |
| 405 | Method not supported |
| 409 | Uniqueness or version conflict. Code `CONFLICT` |
| 415 | Unsupported media type |
| 422 | The syntax is valid and the business rule rejects it |
| 503 | Dependency unavailable. Code `DEPENDENCY_UNAVAILABLE` |
| 500 | Unexpected. Code `INTERNAL_ERROR` |

List operations use `21-pagination.md`. Mutations that must not apply twice use `28-idempotency.md`.
