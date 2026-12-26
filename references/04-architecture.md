# Architecture Guidelines - Spring Boot Java 17+

## Project structure

The source tree is the same for Maven and Gradle. The build file is `pom.xml` or the Gradle file the repository already has, not both. `docs/` exists only when the repository already keeps ADRs.

```
project/
├── src/main/java/
│   ├── com/company/domain/
│   ├── com/company/application/
│   ├── com/company/infrastructure/
│   ├── com/company/presentation/
│   ├── com/company/common/
│   └── com/company/Application.java
├── src/test/java/
├── src/main/resources/
└── docker/
```

## Java 17+ Features Required

### 1. Records for DTOs/Requests/Responses

**MANDATORY**: All request and response objects MUST use records.

```java
/**
 * Record for creating a new user via POST request.
 * Immutable data carrier with automatic equals/hashCode/toString.
 *
 * @param name     The user's full name (non-null, 1-100 chars)
 * @param email    The user's email address (unique, valid email format)
 * @param password The user's password (min 8 chars, hashed in service)
 */
public record CreateUserRequest(
    @NotBlank(message = "Name is required")
    @Size(min = 1, max = 100)
    String name,

    @NotBlank(message = "Email is required")
    @Email(message = "Email must be valid")
    String email,

    @NotBlank(message = "Password is required")
    @Size(min = 8, message = "Password must be at least 8 characters")
    String password
) {
    /**
     * Compact constructor - validates all fields before instantiation.
     */
    public CreateUserRequest {
        Objects.requireNonNull(name, "Name cannot be null");
        Objects.requireNonNull(email, "Email cannot be null");
        Objects.requireNonNull(password, "Password cannot be null");
    }
}

/**
 * Record representing the complete user response after creation.
 * Contains sensitive-stripped data safe for API response.
 *
 * @param id        The unique user identifier (MongoDB String ID)
 * @param name      The user's full name
 * @param email     The user's email address
 * @param createdAt UTC instant of creation
 * @param status    Current user account status (ACTIVE, INACTIVE, SUSPENDED)
 */
public record UserResponse(
    String id,
    String name,
    String email,
    Instant createdAt,
    UserStatus status
) {
    /**
     * Factory method to convert Domain User entity to API response record.
     *
     * @param user the domain User entity
     * @return UserResponse record with safe data
     * @throws NullPointerException if user is null
     */
    public static UserResponse fromDomain(User user) {
        Objects.requireNonNull(user, "User cannot be null");
        return new UserResponse(
            user.getId(),
            user.getName(),
            user.getEmail(),
            user.getCreatedAt(),
            user.getStatus()
        );
    }
}
```

### 2. Sealed Classes for Polymorphism

```java
/**
 * Sealed interface restricting implementations to specific user event types.
 * Enables exhaustive pattern matching and type safety.
 *
 * <p>Named {@code UserDomainEvent} to avoid conflict with the generic
 * {@code DomainEvent<T>} RabbitMQ envelope defined in 20-rabbitmq.md.</p>
 */
public sealed interface UserDomainEvent permits UserCreatedEvent, UserUpdatedEvent {
    /**
     * Returns the UTC instant when the event occurred.
     *
     * @return UTC instant of the event
     */
    Instant occurredAt();
}

/**
 * Concrete implementation of UserDomainEvent for user creation.
 * Uses record to maintain immutability and automatic value semantics.
 *
 * @param userId    The String ID of the created user (MongoDB)
 * @param email     The email of the created user
 * @param occurredAt The UTC instant of creation
 */
public record UserCreatedEvent(
    String userId,
    String email,
    Instant occurredAt
) implements UserDomainEvent {
    /**
     * Compact constructor ensuring data validity.
     */
    public UserCreatedEvent {
        Objects.requireNonNull(userId, "UserId cannot be null");
        Objects.requireNonNull(email, "Email cannot be null");
        Objects.requireNonNull(occurredAt, "OccurredAt cannot be null");
    }
}
```

### 3. Pattern Matching

```java
/**
 * Service demonstrating pattern matching with sealed classes and records.
 * Replaces verbose if-else or switch chains.
 */
@Service
public class EventPublisher {

    /**
     * Process user domain event using pattern matching.
     * Exhaustive matching ensures all event types are handled.
     *
     * @param event the user domain event to process
     */
    public void publish(UserDomainEvent event) {
        if (event instanceof UserCreatedEvent userCreated) {
            notifyNewUser(userCreated.userId(), userCreated.email());
        } else if (event instanceof UserUpdatedEvent userUpdated) {
            notifyUserUpdate(userUpdated.userId());
        }
    }
}
```

## Dependency Injection

All dependencies MUST be injected via constructor. NO field injection.

```java
/**
 * User service with explicit dependency injection.
 * Follows Spring best practices for testability and circular dependency prevention.
 */
@Service
public class UserService {

    private final UserRepository userRepository;
    private final EmailService emailService;
    private final PasswordEncoder passwordEncoder;
    private final MeterRegistry meterRegistry;

    /**
     * Constructor-based dependency injection.
     * Spring automatically wires beans in required order.
     *
     * @param userRepository  repository for user persistence
     * @param emailService    service for sending emails
     * @param passwordEncoder encoder for password hashing
     * @param meterRegistry   registry for custom metrics
     */
    public UserService(
        UserRepository userRepository,
        EmailService emailService,
        PasswordEncoder passwordEncoder,
        MeterRegistry meterRegistry
    ) {
        this.userRepository = Objects.requireNonNull(userRepository, "UserRepository cannot be null");
        this.emailService = Objects.requireNonNull(emailService, "EmailService cannot be null");
        this.passwordEncoder = Objects.requireNonNull(passwordEncoder, "PasswordEncoder cannot be null");
        this.meterRegistry = Objects.requireNonNull(meterRegistry, "MeterRegistry cannot be null");
    }

    /**
     * Creates a new user with email verification.
     *
     * @param request contains name, email, password
     * @return UserResponse with created user details
     * @throws ConflictException        if email is already registered
     * @throws IllegalArgumentException if request validation fails
     */
    @Transactional
    public UserResponse createUser(CreateUserRequest request) {
        // Implementation
    }
}
```

## Repository Pattern

```java
/**
 * Repository interface for User persistence operations.
 * Extends Spring Data MongoDB for automatic CRUD implementation.
 * Define custom queries for domain-specific operations.
 */
public interface UserRepository extends MongoRepository<User, String> {

    /**
     * Find user by email address.
     * Ensures email uniqueness constraint at query level.
     *
     * @param email the email to search for
     * @return Optional containing user if found, empty otherwise
     */
    Optional<User> findByEmail(String email);

    /**
     * Find all users by status created after the specified instant.
     * Used for user retention reports and engagement metrics.
     *
     * @param status       the user status filter (e.g., ACTIVE)
     * @param createdAfter UTC instant threshold
     * @return List of matching users, empty list if none found
     */
    List<User> findByStatusAndCreatedAtAfter(UserStatus status, Instant createdAfter);

    /**
     * Check if email exists without loading full entity.
     * Performance optimization for validation checks.
     *
     * @param email the email to check
     * @return true if email exists, false otherwise
     */
    boolean existsByEmail(String email);
}
```

## Service Layer Design

```java
/**
 * Core business logic service for user operations.
 * Enforces transactional consistency and domain rules.
 * Always returns DTOs/Records, never raw entities.
 */
@Service
@Transactional
@Slf4j
public class UserService {

    private final UserRepository repository;
    private final MeterRegistry meterRegistry;

    /**
     * Retrieves user by String ID with error handling.
     *
     * @param id the user ID to retrieve (MongoDB String)
     * @return UserResponse if found
     * @throws ResourceNotFoundException if user does not exist
     */
    public UserResponse findUserById(String id) {
        Objects.requireNonNull(id, "User ID cannot be null");

        User user = repository.findById(id)
            .orElseThrow(() -> {
                log.warn("User not found. userId={}", id);
                meterRegistry.counter("user.not_found").increment();
                return new ResourceNotFoundException("User not found: " + id);
            });

        return UserResponse.fromDomain(user);
    }

    /**
     * Fetches paginated list of active users.
     *
     * @param pageable pagination and sorting parameters
     * @return PageResponse of UserResponse records
     */
    public PageResponse<UserResponse> listActiveUsers(Pageable pageable) {
        Page<User> page = repository.findByStatus(UserStatus.ACTIVE, pageable);
        return PageResponse.from(page.map(UserResponse::fromDomain));
    }
}
```

## Controller Layer (REST Endpoints)

```java
/**
 * REST controller for user-related HTTP endpoints.
 * Handles request validation, HTTP semantics, and response mapping.
 * Business logic delegated to service layer.
 */
@RestController
@RequestMapping("/api/v1/users")
@Validated
@Slf4j
public class UserController {

    private final UserService userService;

    /**
     * Constructor injection of user service.
     *
     * @param userService the user business logic service
     */
    public UserController(UserService userService) {
        this.userService = Objects.requireNonNull(userService, "UserService cannot be null");
    }

    /**
     * POST endpoint to create a new user.
     * Validates request constraints via @Valid annotation.
     * Returns 201 CREATED with Location header.
     *
     * @param request the user creation request record
     * @return ResponseEntity with created user response and Location header
     */
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ResponseEntity<UserResponse> createUser(
        @Valid @RequestBody CreateUserRequest request
    ) {
        UserResponse created = userService.createUser(request);
        log.info("User created, userId={}", created.id());

        return ResponseEntity
            .created(URI.create("/api/v1/users/" + created.id()))
            .body(created);
    }

    /**
     * GET endpoint to retrieve user by ID.
     * Returns 200 OK on success, 404 NOT FOUND if user doesn't exist.
     *
     * @param id the user identifier (path variable — MongoDB String)
     * @return ResponseEntity with user response
     */
    @GetMapping("/{id}")
    public ResponseEntity<UserResponse> getUserById(@PathVariable String id) {
        log.debug("Retrieving user. id={}", id);
        UserResponse user = userService.findUserById(id);
        return ResponseEntity.ok(user);
    }

    /**
     * GET endpoint to list users with pagination.
     * Query parameters: page (default 0), size (default 20), sort (default createdAt,desc).
     *
     * @param pageable pagination and sorting injected by Spring
     * @return ResponseEntity with paginated user responses
     */
    @GetMapping
    public ResponseEntity<PageResponse<UserResponse>> listUsers(
        @PageableDefault(size = 20, sort = "createdAt", direction = Sort.Direction.DESC)
        Pageable pageable
    ) {
        log.debug("Listing users. page={}, size={}", pageable.getPageNumber(), pageable.getPageSize());
        PageResponse<UserResponse> users = userService.listActiveUsers(pageable);
        return ResponseEntity.ok(users);
    }
}
```

## Exception Handling

Use `19-errors.md` only. That file is the handler, including 404, 405, 415, and 403 before the generic `Exception` handler, and the RFC 9457 body. Do not copy a shorter handler from an older example.

## API Versioning Strategy

```java
// v1 endpoints - stable interface
@RequestMapping("/api/v1/users")
@RestController
public class UserV1Controller {
    // Current stable implementation
}

// v2 endpoints - breaking changes
@RequestMapping("/api/v2/users")
@RestController
public class UserV2Controller {
    // New implementation with breaking changes
    // Maintain v1 for backwards compatibility during deprecation period
}
```

## Environment Configuration

Configuration is split across profile files — see `24-profiles.md`.

```
application.yml      — shared base (always active)
application-dev.yml  — local development
application-test.yml — automated tests
application-prod.yml — production (all values via env var, no defaults)
```

Base `application.yml` (shared settings only, no credentials):

```yaml
spring:
  application:
    name: ${SERVICE_NAME}

management:
  endpoints:
    web:
      exposure:
        include: health,info,metrics,prometheus

security:
  gateway:
    token: ${GATEWAY_TOKEN}
```

Sampling is 1.0 in the dev and test profiles and 0.1 in prod. The base file does not set it. `fail-on-null-for-primitives: false` is set only on Boot 4 when an existing contract requires it (`01-versions.md`). Do not put a secret or a local token default in this file.

## Naming Conventions

| Element | Pattern | Example |
|---------|---------|---------|
| Java Classes | PascalCase | `UserService`, `CreateUserRequest` |
| Methods | camelCase | `createUser()`, `findByEmail()` |
| Constants | UPPER_SNAKE_CASE | `DEFAULT_PAGE_SIZE = 20` |
| Package | lowercase.dot.notation | `com.company.domain.user` |
| Records | PascalCase + Suffix | `CreateUserRequest`, `UserResponse` |
| Request Records | Suffix "Request" | `CreateUserRequest`, `UpdateUserRequest` |
| Response Records | Suffix "Response" | `UserResponse`, `UserListResponse` |

## Implementation Checklist

- [ ] All requests/responses are records
- [ ] All classes have complete JavaDoc comments
- [ ] Constructor injection (no @Autowired fields)
- [ ] Services return Records/DTOs, never raw entities
- [ ] Exception handling centralized in @RestControllerAdvice
- [ ] Transactions managed at service layer (@Transactional)
- [ ] API endpoints versioned (/api/v1/, /api/v2/)
- [ ] HTTP status codes correct (201 for POST, 204 for DELETE, etc.)
- [ ] Input validation via @Valid and custom validators
- [ ] Logging at appropriate levels (info, warn, error)
- [ ] IDs match the database: `String` for MongoDB, `Long` for JPA
- [ ] Timestamps are `Instant` — never `LocalDateTime`
- [ ] List endpoints return `PageResponse<T>` — never Spring's `Page<T>` directly
- [ ] Error codes match 19-errors.md (`VALIDATION_ERROR`, `INTERNAL_ERROR`, etc.)
