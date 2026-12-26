# Identity, tokens, and injection

`18-security.md` is the gateway token, IDOR, secrets, and log redaction. This file is the identity provider and the injection cases that file does not implement. Do not put Keycloak on a downstream service. Downstream trusts the gateway filter.

Use this file when the task is the BFF, the auth service, or a service that already validates JWTs.

## OAuth2 and OpenID Connect

- The BFF is an OAuth2 client or a resource server, using `spring-boot-starter-oauth2-resource-server` or `spring-boot-starter-oauth2-client` as the project already does. Add one of them only when the task is to authenticate users.
- Authorization code with PKCE for a user-facing login. Client credentials for a machine client. Do not invent a password grant.
- The issuer, jwk-set URI, and audiences come from configuration. No default issuer in the base profile. A local issuer is allowed only in the dev profile.
- Validate issuer, audience, and expiry. A token that fails validation is 401 `UNAUTHORIZED`. Do not log the token.
- Scopes and roles travel in the claims the provider actually issues. Map them to authorities in one converter. Do not read roles from a header the client can set on the BFF.
- Downstream services still require the gateway token from `18-security.md`. The BFF forwards an identity header only after it has validated the token, and the downstream filter rejects requests that did not come through the gateway.

## JWT

- Prefer the resource-server starter, which checks the signature against the JWKS. Do not hand-roll HMAC verification unless the project already does and the user did not ask to replace it.
- Algorithm is an allow-list (`RS256` or the project's existing alg). Reject `none` and reject a token whose `alg` header picks the key.
- Clock skew is a few seconds, not hours.
- Access tokens are short-lived. A refresh token is stored and rotated by the auth service, not logged, not put in a URL.

## Keycloak

Add the Keycloak adapter or the standard resource-server issuer only when the user names Keycloak or the configuration already points at it.

- Issuer URI is the realm URL, from configuration.
- The client in Keycloak is confidential for the BFF. The secret is `KEYCLOAK_CLIENT_SECRET` with no default in the base file.
- Roles come from the realm or client roles the realm actually issues. Document the role names in the service README only as the names the code checks.
- Do not vendor a Keycloak version in an example here. Use the Boot-managed starter and the issuer URL.
- Tests use a stub JWKS (`37-more-tests.md`) or a Testcontainers Keycloak only when the user asks for a real realm. A unit test of the converter does not need a realm.

## RBAC

Check authorization in the service that owns the data, not only in the filter. A role lets the caller attempt the action. The owner check from `18-security.md` still applies: a caller must not read another caller's resource by changing the id.

Missing authentication is 401. Authentication present and not allowed is 403. Do not collapse both into 403.

## CORS and CSRF

CSRF stays disabled for a stateless token API, as `18-security.md` says, because the browser is not sending a cookie session. If the service uses a cookie session, enable CSRF and do not disable it.

CORS is an allow-list of origins in configuration. No `*` with credentials. The list in prod is the real front ends, not localhost.

## Passwords and cryptography

- Passwords are encoded with the Boot `PasswordEncoder` (bcrypt). Do not store or log the raw password. Do not write a custom hash.
- Encryption keys, IVs, and forbidden algorithms are in `workflows/secrets.md`.
- Compare secrets with `MessageDigest.isEqual` or the encoder's matches. Do not use `String.equals` on a token.
- TLS is terminated at the ingress. Do not disable certificate checks on a server call.

## Injection and browser attacks

- SQL: bind parameters. The JDBC section of `33-data.md` applies. A native query concatenating a request value is a defect.
- NoSQL: MongoDB criteria and repository methods bind values. Do not build a query from a JSON object the client posts (`$where`, `$gt` supplied by the caller). A sort field is an allow-list, not the raw query parameter.
- XSS: responses are JSON, `Content-Type: application/json` or `application/problem+json`. Do not reflect HTML. Do not build HTML from a request field.
- SSRF: a URL the client sends is not fetched unless the task is to fetch a URL. If it is, allow-list the scheme (`https`) and the host, reject link-local and metadata addresses, and set a timeout. Do not pass the client URL to `RestClient` unchecked.
- Mass assignment: the request body is a record of the fields the caller may set. Do not bind a request onto an entity. The id, the owner, the role, and the version are set by the service.

## OWASP and API notes

Treat the current OWASP Top 10 as the review list: access control (`18-security.md`), cryptographic failures, injection (this file), insecure design, security misconfiguration (actuator exposure in `18-security.md`), vulnerable components (`36-scenarios.md`), authentication failures (this file), integrity failures, logging failures (no PII, no token), and SSRF (this file).

A finding becomes a code change when it is present in this repository. Do not add a control whose threat is not in the service.
