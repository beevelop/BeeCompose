# Sentry

Self-hosted [Sentry](https://sentry.io) error and performance monitoring.

## Architecture

Sentry 26.x is a multi-service stack. Application images come from GHCR. Infrastructure images also use Docker Hub and GitLab.

| Layer | Services |
|---|---|
| **Ingress** | Traefik routes the UI and application API to web, and ingestion to Relay |
| **Application** | web, events/attachments consumers, task workers, sentry-cleanup |
| **Snuba** | snuba-api, Kafka consumers, replacer and subscription schedulers |
| **Symbolicator** | symbolicator + symbolicator-cleanup |
| **Message Queue** | Kafka (KRaft mode, no ZooKeeper) |
| **Databases** | PostgreSQL + PgBouncer, ClickHouse |
| **Cache** | Redis, Memcached |
| **Mail** | SMTP (exim4) |
| **Task Queue** | taskbroker + taskscheduler + taskworker |
| **Profiling** (feature-complete only) | vroom + seaweedfs |
| **Uptime** (feature-complete only) | uptime-checker |

`kafka-init` creates the core error-processing and taskworker topics idempotently before Snuba services start.
`relay-init` runs once before web starts and exits after preparing Relay's identity.

### Profiles

| Profile | Running containers after initialization | RAM |
|---|---|---|
| `errors-only` (default) | 27 | ~8 GB |
| `feature-complete` | 52 | ~16 GB |

## Prerequisites

- Docker 25.0+, Docker Compose v2.34.0+
- Traefik running with `traefik_default` network

## Deployment

### 1. Clone or download the service directory

Settings use named volumes and inline Compose configs — no bind-mounted directories are needed in the working directory alongside `docker-compose.yml`.

### 2. Configure environment

Run the commands below from `services/sentry/`. Both Compose and `bc` can
use the same private file. For a fresh installation, create it once.

```bash
(umask 077 && cp -n .env.example .env.sentry)
# Edit .env.sentry with your domain and settings
```

If your existing private file is `.env.local`, preserve it and run
`ln -s .env.local .env.sentry` once if `.env.sentry` is absent. Check the
settings before switching from a local Compose file to a published version.

### 3. Prepare Kafka, ClickHouse and Relay

#### Kafka

Fresh deployments use Confluent Platform 8.4.1 for both the KRaft broker
and the topic initialization tools. Keep `KAFKA_BROKER_IMAGE` (broker) and
`KAFKA_IMAGE` (tools) on the same release. A single default version lets
Dependabot update both references together.

**Before upgrading any existing Kafka volume**, record the stored cluster
ID on the running broker. If the broker is stopped, read the same file from
a read-only copy of its data volume.

```sh
docker compose --env-file .env.sentry exec -T kafka cat /var/lib/kafka/data/meta.properties
```

Set `SENTRY_KAFKA_CLUSTER_ID` in your private env file to the exact value
after `cluster.id=`. Keep this setting across upgrades. The old Compose
default ended in `Qk`, but Kafka 7.6 wrote the same UUID as
`MkU3OEVBNTcwNTJENDM2Qg`. Newer images compare the exact text and reject
a mismatch. If your volume contains the spelling ending in `Qk`, preserve
that spelling. Never edit `meta.properties` or reformat a volume to bypass
the check. Fresh installations can use the canonical default.

**Existing 7.6 installations must stage the upgrade.** Before running the
new stack, follow [Confluent's upgrade guide](https://docs.confluent.io/platform/8.4/installation/upgrade.html).

1. Stop ingestion, drain consumers, stop the stack and take a tested cold
   backup including the Kafka data volume and KRaft metadata. Keep the
   cluster ID, node ID and volume names unchanged. Plan downtime for the
   single combined broker and controller.
2. Pin both image variables in your deployment env file to the same tested
   7.9.x release. Follow the [7.9 upgrade steps](https://docs.confluent.io/platform/7.9/installation/upgrade.html).
   Check `DeprecatedRequestsPerSec` under load and upgrade any legacy
   clients before proceeding. Migrate custom Log4j settings to Log4j 2.
3. After testing a restored copy, remove both pins to use the 8.4 defaults.
   Verify topic creation and consumer progress before finalizing the Kafka
   metadata upgrade. Metadata changes can prevent a downgrade. For rollback
   restore the backup with the previous stack.

#### ClickHouse and Relay

Snuba 26.12.2 requires ClickHouse 26.8.36.3 or later. This stack switches
from Altinity Stable 25.8 to the official ClickHouse image.

Before upgrading, stop writes, back up the data and test restoration.
If still on 25.3, upgrade to 25.8 on the previous stack first, following
[upstream's upgrade sequence](https://github.com/getsentry/self-hosted/blob/26.12.2/install/upgrade-clickhouse.sh).
Remove any Altinity override before starting the new image. To override the
default, set `CLICKHOUSE_IMAGE` to a complete official image reference.
Verify the version with `docker compose --env-file .env.sentry exec clickhouse clickhouse-client -q 'SELECT version()'`
after starting ClickHouse. For rollback, restore the backup with the previous
stack instead of starting the old image on upgraded data.

Set a unique `CLICKHOUSE_PASSWORD` in `.env.sentry` for ClickHouse and Snuba.
For an existing installation, use the configured password and check any
custom user configuration before migrating.

#### Relay identity and ingestion

Relay runs in managed processing mode. It authenticates to Sentry web and
sends events to Kafka using Redis for processing. The network-disabled
`relay-init` job uses the pinned Sentry image to generate credentials only
if missing. The secret stays in `sentry-relay-config`, mounted only by
the initializer and Relay. Web reads the public identity from
`sentry-relay-public`.

On upgrade, stop ingestion and back up the existing configuration volumes
securely. The previous proxy configuration could acknowledge events
without delivering them to Kafka. Remove any proxy-mode overrides. Preserve
any existing `credentials.json` in `sentry-relay-config`. It must be a regular
file owned by UID 65532 with mode 0600. If initialization rejects an existing
identity, restore a valid backup or correct the ownership and permissions.
Avoid printing credentials or committing them to Git.

Web disables open Relay registration. If you have other trusted Relays,
preserve their public identities in `SENTRY_RELAY_STATIC_AUTH` in
`sentry.conf.py`. Check for a conflicting `relay.static_auth` YAML override
that would replace the combined mapping. After startup, confirm that Relay
is healthy and a test error appears in its project before resuming traffic.

#### HTTPS routing

Set `SERVICE_DOMAIN` to your public hostname without a scheme and set Sentry's
public URL prefix to `https://<your-hostname>` during setup. Ensure your
Traefik entrypoint forwards the original Host and `X-Forwarded-Proto: https`.
For a tunnel, enforce HTTPS at Cloudflare and update the
[Traefik tunnel stack](../traefik-tunnel/) first. Django uses secure cookies.

The [upstream routing rules](https://github.com/getsentry/self-hosted/blob/26.12.2/nginx.conf)
send `/api/store/`, positive numeric project paths such as `/api/42/envelope/`
and `/api/0/relays/` to Relay on port 3000. Web serves login, the rest of the
API and static files on port 9000. Traefik maps `/_assets/` to
`/_static/dist/sentry/`. Neither port needs a host binding.

On upgrade, remove any old catch-all route to Relay. Replace `http://web:9000`
in custom Relay or `system.internal-url-prefix` settings with
`http://sentry-web-internal:9000`. The `web` name can refer to another
stack on `traefik_default`. Include the public hostname and
`sentry-web-internal` in custom `ALLOWED_HOSTS` settings. If Docker injects
HTTP proxies, add `sentry-web-internal`, `127.0.0.1` and `0.0.0.0` to Relay's
`NO_PROXY` and `no_proxy` lists. Include `taskbroker` for the taskworker
so it can build Relay project configurations over gRPC. Preserve the
`sentry-relay-config` volume.
Compose mounts the inline configuration at `/work/.relay/config.yml`.

After completing any migrations below, recreate **both** web and Relay
with the updated stack. Check login, static assets and delivery of a test event.

The stack reads `/etc/sentry/sentry.conf.py` when present. Sentry loads
`/etc/sentry/config.yml` directly, so YAML options take precedence over
legacy Python settings. Either file can be used alone. The wrapper selects
the Compose Kafka broker and enables the full feature set whenever
`COMPOSE_PROFILES` includes `feature-complete`.

### 4. Configure the Sentry secret key

For an upgrade, preserve the current key from your existing deployment. Only generate a new key for a fresh installation.

```bash
openssl rand -hex 32
```

Copy the output into `.env.sentry` as `SENTRY_SECRET_KEY`.

### 5. Run database migrations

#### Upgrading existing stores

Before changing images, preserve the current environment and stack version.
Stop ingestion, drain queues, quiesce workers and back up **all** stores.
Rehearse the upgrade and restore on disposable copies. Pin the old images
in your private env file until each migration is ready. Upgrade one store at
a time and roll back using its pre-upgrade backup if verification fails.

- **PostgreSQL and PgBouncer.** Keep `POSTGRES_IMAGE` on your current major
  version while preparing a [PostgreSQL migration](../../docs/POSTGRES_UPGRADE.md).
  The Sentry service is `postgres`, the volume is `sentry-postgres`, and the
  default role and database are both `postgres`. Explicit `PGDATA` keeps
  `/var/lib/postgresql/data` on the existing volume with PostgreSQL 18 and
  newer. It cannot convert a 14 cluster into a 19 cluster. Restore a logical
  dump and any extra roles and grants to a **new** volume, or use a tested
  `pg_upgrade` procedure. Connect directly to PostgreSQL for backup and
  restore, bypassing the transaction pool. Verify the database and role
  through PgBouncer before running the Sentry migration. The private network
  uses trust authentication. Never publish either database port.
- **ClickHouse.** Use the staged upgrade in step 3. When moving from 26.8
  to 26.12, verify the Snuba schema and existing event queries on the
  restored copy before cutover. The health check runs a native SQL query.
- **Redis.** Back up the entire `sentry-redis` volume, including RDB and any
  AOF files. For the 6.2 to 8 transition, test loading the data through a
  supported 7.x intermediate version and follow the
  [Redis upgrade guide](https://redis.io/docs/latest/operate/oss_and_stack/install/upgrade/).
  Retain `volatile-lru`, check persistence status and queue processing after
  each step, and use the original backup for a downgrade.
- **Memcached.** Restarting drops its disposable cache. Keep the item size
  aligned with `SENTRY_MAX_EXTERNAL_SOURCEMAP_SIZE` and expect a cold cache.
- **SeaweedFS (feature-complete).** Stop SeaweedFS and back up the entire
  `sentry-seaweedfs` volume, including `/data/idx`. Keep the `_large_disk`
  image and `server` mode. On a restored copy, read an existing profile and
  write and read a new object in the `profiles` bucket before cutover.

#### Initializing Sentry and Snuba

Follow the [26.12.2 self-hosted installer](https://github.com/getsentry/self-hosted/tree/26.12.2/install)
for upgrades. On a fresh database initialize
Snuba and create Kafka topics before starting consumers.

```bash
docker compose --env-file .env.sentry run --rm snuba-api bootstrap --force
docker compose --env-file .env.sentry run --rm web upgrade --noinput --create-kafka-topics
```

### 6. Create an admin user

```bash
docker compose --env-file .env.sentry run --rm web createuser --email admin@example.com --superuser
```

### 7. Start the stack

#### Profile storage (feature-complete only)

Set `COMPOSE_PROFILES=feature-complete` in `.env.sentry`. SeaweedFS allocates
volumes from free disk space in roughly 30 GiB units. Leave room for both
profile data and metadata. Check the logs for `No writable volumes` even
if the health check passes. If Docker injects proxies, include `seaweedfs`
in the `NO_PROXY` and `no_proxy` lists for Vroom and Sentry.

On a **fresh installation**, start SeaweedFS and check its buckets.

```sh
docker compose --env-file .env.sentry up -d --wait seaweedfs
printf '%s\n' 's3.bucket.list' | docker compose --env-file .env.sentry exec -T seaweedfs weed shell
```

Only if `profiles` is absent, create it with the default S3 identity.

```sh
printf '%s\n' 's3.bucket.create -name=profiles -owner=admin-sentry' | docker compose --env-file .env.sentry exec -T seaweedfs weed shell
```

Verify that Sentry's [`filestore.profiles-backend` and `filestore.profiles-options`](https://github.com/getsentry/self-hosted/blob/26.12.2/sentry/config.example.yml#L104-L114)
in `/etc/sentry/config.yml` point to the same bucket as Vroom.
The stack applies no automatic S3 expiry. Review bucket lifecycle policies
separately from `SENTRY_EVENT_RETENTION_DAYS`.

When upgrading, check for the orphaned `sentry-vroom-cleanup` container.
Its local file cleanup could not expire S3 objects. Stop that container
after confirming its identity and preserve both `sentry-vroom` and
`sentry-seaweedfs` volumes.

#### Start services

Run the command for your chosen profile. For the default profile, leave
`COMPOSE_PROFILES` unset or set it to `errors-only`.

```bash
# Errors-only (default, 27 containers)
docker compose --env-file .env.sentry up -d

# Feature-complete (52 containers)
COMPOSE_PROFILES=feature-complete docker compose --env-file .env.sentry up -d
```

For `feature-complete`, verify the profiling service after startup.

```sh
docker compose --env-file .env.sentry exec -T vroom /bin/vroom healthcheck
```

This checks Vroom itself. To verify the storage connection, send a test
profile from an instrumented client and open it in Sentry. After an
upgrade, also check that a previously stored profile still opens.

### With bc CLI

After initialization, run from the directory containing `.env.sentry`.

```bash
bc sentry up
```

### Direct OCI deployment

```bash
docker compose -f oci://ghcr.io/beevelop/sentry:latest --env-file .env.sentry up -d
```

## Directory Structure

```
services/sentry/
 docker-compose.yml
 .env.example              # Configuration template
 sentry.env                # Runtime template (keep secrets out of Git)
 sentry/                   # Reference config — customize via named volume after init
   sentry.conf.py          # Django settings reference
   config.yml              # Sentry YAML options reference
   entrypoint.sh           # Container entrypoint reference
```

> **Named volumes** hold persistent configuration, including `sentry-config`
> and `sentry-relay-config`. Compose mounts the inline settings and Relay
> configuration separately. No bind-mounted host directories are required.

## Environment Variables

| Variable | Default | Description |
|---|---|---|
| `SERVICE_DOMAIN` | `sentry.example.com` | Public hostname (Traefik routing) |
| `COMPOSE_PROFILES` | `errors-only` | `errors-only` or `feature-complete` |
| `SENTRY_EVENT_RETENTION_DAYS` | `90` | Days to retain event data |
| `SENTRY_MAIL_HOST` | — | FQDN for outbound mail (e.g. `sentry.example.com`) |
| `SENTRY_TASKWORKER_CONCURRENCY` | `4` | Parallel task worker processes |
| `SENTRY_SECRET_KEY` | — | **Required.** Django secret key (set in `.env.sentry`) |

## Worker changes in 26.11

The consumer list follows the [upstream stack](https://github.com/getsentry/self-hosted/blob/26.11.0/docker-compose.yml).
It drops the standalone subscription result, generic metrics and other retired
consumers. Review any orphaned containers before removing them. The optional
accepted outcomes consumer runs in the feature-complete profile. Override
`SENTRY_KAFKA_MAX_POLL_INTERVAL_MS` to change the 300000 ms consumer limit.

## Upgrading from 25.x

Review the upstream upgrade sequence before moving between Sentry releases.
Follow steps 3–5 above for Kafka, data stores and application migrations.
Keep the existing `SENTRY_SECRET_KEY` and verify ingestion before resuming traffic.

## Upgrading from 24.x

The internal architecture changed significantly in 25.x+:
- Keep the existing `SENTRY_SECRET_KEY`.
- Plan capacity for specialized Kafka consumers.
- PostgreSQL trust auth replaces password auth (pgbouncer handles connections)
- Redis, ClickHouse, Kafka, Snuba, Relay, Symbolicator are now required
