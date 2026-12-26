# Messaging reliability — inbox, ack, Kafka, redrive

`20-rabbitmq.md` is the RabbitMQ topology and the choreography saga. This file is delivery, the outbox relay, ordering, Kafka, and redrive. Read the file that matches the broker on the classpath.

Do not add Kafka to a RabbitMQ service, or RabbitMQ to a Kafka service, unless the user asks. Do not copy ack, exchange, or offset settings from one broker to the other.

A charge the caller must see now stays synchronous (`13-sync-async.md`).

## Outbox

When the database row and the event must commit together, write both in the same transaction. The event row is the outbox. A relay publishes it after commit. Do not publish inside the transaction and do not publish before commit.

Relational outbox table, created by Flyway or Liquibase, not by Hibernate:

| Column | Purpose |
|---|---|
| `id` | Primary key |
| `aggregate_type`, `aggregate_id` | What changed |
| `event_type` | Routing key or Kafka record key purpose |
| `payload` | JSON of the event record. No PII beyond what consumers need |
| `headers` | `traceId`, event version |
| `created_at` | `Instant` |
| `published_at` | Null until the relay confirms |

MongoDB: a document in `outbox` with the same fields, written in the same multi-document transaction when the deployment is a replica set. On a standalone MongoDB node there is no multi-document transaction. Say so and do not pretend the write and the event are atomic. Prefer a single document that contains the state and the pending event, and have the relay clear it.

Relay: a scheduled reader takes unpublished rows in `created_at` order, publishes, and sets `published_at` only after the broker confirms. A row that fails stays unpublished and is retried. Do not delete the row on publish failure.

The relay is not a new framework. It is one `@Component` the application schedules. If nothing calls it, do not add it.

## Inbox and duplicates

Delivery is at-least-once. The consumer stores the event id in an inbox table or collection with a unique constraint before it applies the business change. Both writes are one transaction.

A duplicate insert fails the unique constraint. The consumer acknowledges the duplicate and does not apply the change again. That is the deduplication.

The inbox id is the producer event id, not a new random id per delivery.

## RabbitMQ ack and nack

Publisher confirms are already required (`20-rabbitmq.md`): `publisher-confirm-type: correlated`. A confirm means the exchange accepted the message. It does not mean a consumer finished.

Consumers use manual acknowledgement.

- Success, including a duplicate caught by the inbox: `basicAck`, one message.
- Transient failure (database unavailable, timeout): `basicNack` with requeue true, bounded by the retry policy. Then the message goes to the DLQ.
- Poison message (payload that will never parse, or a business rejection that retry cannot fix): `basicNack` with requeue false, so the dead-letter exchange routes it to the DLQ.
- Do not auto-ack. Do not ack before the transaction commits. Ack after commit. If the process dies after commit and before ack, the inbox makes the redelivery safe.

Retry with exponential backoff and jitter, capped. Backoff sleeps the consumer of that message, or uses a delayed retry queue. It does not spin a tight loop. Do not retry a non-idempotent handler that has no inbox.

The DLQ name and the dead-letter exchange are in `20-rabbitmq.md`. Bind the queue with `x-dead-letter-exchange` and `x-dead-letter-routing-key`.

## Ordering

RabbitMQ does not reorder a single queue while one consumer processes it, and does not guarantee order across queues or after a nack with requeue. If order matters for one aggregate, set the routing key to the aggregate id and consume that queue with one consumer, or stop and use the ordering rule below.

Kafka order is per partition. The record key is the aggregate id, so one aggregate stays on one partition.

If a stale event can arrive late, the payload carries a monotonic version. The consumer applies it only when `event.version` is greater than the stored version. An older version is acked and ignored. Do not apply it.

## Event version and correlation

The envelope carries `version` starting at 1 (`20-rabbitmq.md`). A compatible change adds an optional field. A breaking change increments the version and keeps a consumer that understands the previous version until producers have moved. Do not remove a field in the same release that consumers still read.

`traceId` goes in the message header. The consumer puts it in MDC for the handling logs and does not log the payload when the payload has PII.

## Saga

Choreography is the default in `20-rabbitmq.md`: each service publishes the next fact. There is no orchestrator process.

Add an orchestrator only when the user asks or the project already has one. It is one service that sends commands and tracks state. Do not also choreograph the same flow.

## Kafka

Apply this section only when `spring-kafka` is on the classpath or the user asks for Kafka.

- Dependency: `spring-boot-starter-kafka` (or `spring-kafka` managed by the Boot parent). Do not add the Rabbit starter beside it unless the user asks.
- Topic names: `{domain}.{event}`. Partitions are a capacity decision, not 1 by default if throughput matters, and not a huge number by habit. The key is the aggregate id.
- Producer: `acks=all`, idempotence enabled. Retries are the client's. A send that must commit with the database goes through the outbox relay, not a send inside the transaction.
- Consumer: one group id per service. `enable.auto.commit` false. Commit the offset after the inbox transaction commits.
- A transient failure uses `DefaultErrorHandler` with exponential backoff and a `DeadLetterPublishingRecoverer` to `{topic}.dlt`. A poison record goes to the DLT without blocking the partition forever. Set `max.poll.interval` and the backoff cap so a stuck record is dead-lettered.
- Do not use `basicAck`, exchanges, or routing keys in Kafka configuration. Do not use offsets or consumer groups in RabbitMQ configuration.
- Tests use Testcontainers' Kafka module when Docker is available. Do not point tests at a shared broker.

## Reprocess

Reprocess only after the defect that poisoned the message is fixed.

1. Stop the consumer or leave it on the fixed build.
2. Read the DLQ or DLT. Inspect the id and the code, not a PII dump.
3. Publish a copy back to the original queue or topic. Keep the same event id.
4. The inbox applies it once. A second copy is acked and skipped.
5. Do not ack the dead letter until the republish has been confirmed.
6. Do not requeue a poison payload unchanged if the handler will fail it again.

## What the consumer test must show

- A new event is applied once and acked.
- The same event id is acked and not applied twice.
- An older version is ignored.
- A poison payload is dead-lettered and not requeued forever.
- A broker outage leaves the outbox row unpublished, and the relay sends it after the broker returns.
