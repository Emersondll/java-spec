# Secrets and keys

What to do when a Java project contains a password, token, API key, private key, or certificate, and how each kind should be kept. The request filter, roles, and ownership are in `../18-security.md`. OAuth2 and JWT validation are in `../35-identity.md`. The pipeline, Vault, and Kubernetes are in `../31-cicd.md`.

## Rules that never bend

- Never print a secret: not in the chat, the report, a log, a commit message, or a test. Name the file, the line, and the kind.
- Never test a found credential by using it.
- Never move a real value into another file of the repository, including `.env.example`, a test, or a comment.
- Never rotate a credential, rewrite Git history, or force-push. Those belong to the owner. Say exactly what has to be done.
- Deleting the line does not fix a leak. A value that reached a commit is still in the history, so it must be replaced at its provider.

## 1. Look

| When | Scope |
|---|---|
| Any task | The configuration and the classes you open |
| Security task, review, or new service | The whole repository |
| Before a commit you were asked to make | The staged files |

```bash
python3 <skill-dir>/scripts/audit_java.py <project-dir>   # hardcoded-secret, tracked-secret-file, weak-crypto
gitleaks dir . --redact                                   # when it is installed
gitleaks git . --redact                                   # history
```

Always pass `--redact`. The audit script hides the value by itself. Both miss things, so also read what a tool cannot judge: a secret built from pieces, a token compared with `equals`, a key logged at DEBUG, and a certificate check that was turned off.

## 2. Classify

| Finding | Severity |
|---|---|
| Real credential or private key in a tracked file or in the history | Critical |
| Default for a secret in the base or prod profile, such as `${DB_PASSWORD:admin}` | High |
| Secret in a log, a URL, an exception message, or an API response | High |
| Certificate or host name check disabled, `NoOpPasswordEncoder`, password hashed with MD5 or SHA | High |
| `AES/ECB`, `DES`, fixed IV, or a key derived from a constant | High |
| Local value in the dev or test profile that opens nothing outside the machine | None. It is allowed |

When you cannot tell whether a value is real, treat it as real.

## 3. Act

| Mode | Action |
|---|---|
| Review only | Report. Do not edit |
| A change, and the finding is in a file the task touches | Fix it as in section 4 and report it |
| A change, and the finding is elsewhere | Report it first in the report, with the fix ready to apply. Do not widen the task |
| The task is security | Fix every finding in the working tree, one kind at a time |
| You were asked to commit and a staged file has a secret | Do not commit. Report it |

Externalizing a value changes the deployment: without the variable, the service does not start. List every new variable, where it must be set, and that it must exist before the deploy.

## 4. Fix

1. Replace the literal with a placeholder that has no default: `${PAYMENT_API_KEY}`. A local default goes only in the dev profile, and only when it opens nothing real.
2. Read it once, through the constructor. Use `@Value` for one value and a `@ConfigurationProperties` record for a group. Reject a blank value: an empty variable passes the placeholder, and an empty token can match an empty header.
3. Override `toString` in a record that holds a secret, because the generated one prints it.
4. Add the variable name, without its value, to `.env.example` and to the configuration table in the project documents.
5. Make sure `.gitignore` covers `.env` and key files (`../30-git.md`). For a file that is already tracked, `git rm --cached <file>` stops tracking it and keeps the local copy.
6. Set the variable in the store the project already uses. Do not add Vault to a project that does not have it.
7. Run the tests, then the audit again.

```java
/**
 * Credentials of the payment gateway.
 *
 * @param url    base URL
 * @param apiKey secret key, never logged
 * @author Emerson Lima
 */
@Validated
@ConfigurationProperties("payment.gateway")
public record PaymentGatewayProperties(@NotNull URI url, @NotBlank String apiKey) {

    @Override
    public String toString() {
        return "PaymentGatewayProperties[url=" + url + ", apiKey=***]";
    }
}
```

Register it with `@ConfigurationPropertiesScan` or `@EnableConfigurationProperties`. `@Validated` needs `spring-boot-starter-validation`.

## 5. How to keep each kind

| Kind | Approach |
|---|---|
| Database and broker password | Environment variable from the platform store. One user per service, with only the rights it needs |
| Internal gateway token | At least 32 random bytes: `openssl rand -base64 32`. Different in each environment. Sent to internal services only |
| API key of a partner | Environment variable. Separate test and production keys. Sent in a header, never in a URL |
| Key that validates a JWT | Public key, from the issuer's JWKS. The service holds no secret (`../35-identity.md`) |
| Key that signs a JWT | Asymmetric private key, only in the auth service, with a `kid`. A project that already signs with HMAC keeps it, with a key of at least 32 random bytes |
| User password | `PasswordEncoder`. Never encrypted, never a plain hash |
| Key that encrypts data | From the store, never from the code. `AES/GCM/NoPadding`, a new 12-byte IV from `SecureRandom` for every message, and the key id stored beside the ciphertext so the key can change |
| Private key or keystore file | Mounted by the platform at run time. Not in `src/main/resources`, not in the image |
| Pipeline credential | The CI secret store. Prefer OIDC over a long-lived cloud key |

Use one of these stores: the one the project has, or Kubernetes Secrets with encryption at rest, a cloud secret manager, or Vault. A `.env` file is for the developer's machine only.

## 6. Rotation

Tell the owner to do this for every value that reached a commit, a log, or a chat, in this order:

1. Create a new credential at the provider.
2. Set it in each environment and deploy.
3. Revoke the old one, and check the provider's access log for use you do not recognize.
4. Decide whether to clean the Git history. It is optional once the old value is revoked, and it affects every clone.

For a rotation without downtime, the receiver accepts the old and the new value for a short time. A JWT issuer publishes both public keys in the JWKS until the last old token expires. Build this only when the task asks for it.

## 7. Report

Put the secrets first:

```text
CRITICAL  src/main/resources/application-prod.yml:14  database password in a tracked file
  Done:   replaced with ${DATASOURCE_PASSWORD}, no default
  Owner:  replace the password at the database, set DATASOURCE_PASSWORD before the next deploy
  In Git history: yes
```

## Checklist

- [ ] No value of a secret appears in the report, the diff you added, or the logs
- [ ] Every secret in the files you touched is a placeholder without a default
- [ ] A missing or blank secret stops the startup, and a test proves it
- [ ] New variables are listed for the owner, with the environments that need them
- [ ] Every value that reached a commit is reported for rotation
- [ ] The audit script shows no `hardcoded-secret`, `tracked-secret-file`, or `weak-crypto`
