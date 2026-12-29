# Redash

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Redash is an open-source data visualization and dashboarding tool that connects to multiple data sources. This stack provides a complete Redash deployment with PostgreSQL, Redis, and Nginx reverse proxy.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Database and access

Generate separate `DB_PASS` and `REDASH_COOKIE_SECRET` values with
`openssl rand -hex 32` before first startup. New database
volumes use password authentication. On existing volumes set the PostgreSQL
role password and review `pg_hba.conf` separately. Changing the environment
alone does not remove existing trust rules. Use Traefik for HTTP access.
Port 5000 is now internal to the stack.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before changing database majors. Drain jobs before replacing Redis. This
stack has no named Redis volume. Upgrade the server, scheduler and workers
together. Preserve `REDASH_COOKIE_SECRET` because it also protects stored
data source credentials when no separate encryption key was configured.

[Redash 26.9](https://github.com/getredash/redash/releases/tag/v26.9.0)
adds no database migrations relative to 26.3. Recheck query permissions
and alert subscriptions, rotate any previously exposed query API keys
and review log parsers for the move from usernames to user IDs. Custom
JavaScript charts are disabled by default. Verify a new query completes,
refresh a data source schema and test a scheduled query.

## Quick Start

**New installations only.** Keep the database password and
`REDASH_COOKIE_SECRET` on upgrades. Run `create_db` only for an empty database.
Restrict access until you create the first administrator.

In a private deployment directory, use Bash and OpenSSL to create `.env.redash`.
The command refuses to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  db_password=$(openssl rand -hex 32)
  cookie_secret=$(openssl rand -hex 32)
  cat > .env.redash <<EOF
COMPOSE_PROJECT_NAME=redash
SERVICE_DOMAIN=redash.example.com
DB_PASS=$db_password
REDASH_COOKIE_SECRET=$cookie_secret
EOF
)
```

Set `SERVICE_DOMAIN` to your domain before starting.
Back up the file securely and choose one deployment method below.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
# First installation only
bc redash run --rm server create_db
bc redash up
bc redash ps
```

### Manual Deployment

```bash
# First installation only
docker compose -f oci://ghcr.io/beevelop/redash:latest --env-file .env.redash run --rm server create_db
docker compose -f oci://ghcr.io/beevelop/redash:latest --env-file .env.redash up -d --pull always
docker compose -f oci://ghcr.io/beevelop/redash:latest --env-file .env.redash ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | redash-postgres | Primary database |
| Redis | redash-redis | Cache and task queue |
| Nginx | redash-nginx | Reverse proxy |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| redash-nginx | redash/nginx:latest | Nginx reverse proxy |
| redash-server | redash/redash | Redash web server |
| redash-scheduler | redash/redash | Schedule recurring jobs |
| redash-worker | redash/redash | Execute queries and background jobs |
| redash-postgres | postgres | PostgreSQL database |
| redash-redis | redis | Redis cache and queue |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Traefik routing | `redash.example.com` |
| `DB_PASS` | URL-safe PostgreSQL password | `openssl rand -hex 32` |
| `REDASH_COOKIE_SECRET` | Secret key for session cookies (32+ chars) | `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `redash` |
| `REDASH_IMAGE` | Redash image reference | See `docker-compose.yml` |
| `REDASH_NGINX_IMAGE` | Nginx image reference | `redash/nginx:latest` |
| `REDIS_IMAGE` | Redis image reference | See `docker-compose.yml` |
| `POSTGRES_IMAGE` | PostgreSQL image reference | See `docker-compose.yml` |
| `WORKERS_COUNT` | Background worker processes | `2` |

### Pre-configured

These are set in the docker-compose.yml:

| Variable | Value | Purpose |
|----------|-------|---------|
| `REDASH_REDIS_URL` | `redis://redis:6379/0` | Redis connection |
| `REDASH_DATABASE_URL` | `postgresql://postgres:<DB_PASS>@postgres/postgres` | PostgreSQL connection |
| `REDASH_WEB_WORKERS` | `4` | Number of web workers |
| `QUEUES` | Unset | [Default RQ queues](https://github.com/getredash/redash/blob/v26.9.0/redash/worker.py) for interactive queries, scheduled queries, schema updates, email and periodic tasks |

## Volumes

| Volume | Purpose |
|--------|---------|
| `redash_postgres_data` | PostgreSQL database files |

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 5000 | HTTP | Internal only |

## Post-Deployment

### Create Admin User

1. Navigate to `https://redash.example.com`
2. Fill in the setup form with your organization name and admin credentials
3. Click "Setup" to create the initial admin account

### Add Data Sources

1. Go to Settings > Data Sources
2. Click "New Data Source"
3. Select your database type (PostgreSQL, MySQL, BigQuery, etc.)
4. Configure connection settings
5. Test and save

### Create Your First Query

1. Click "Create" > "Query"
2. Select a data source
3. Write your SQL query
4. Click "Execute" to run
5. Save and optionally add to a dashboard

## Common Operations

### Using bc CLI

```bash
bc redash logs -f              # View logs
bc redash logs -f server  # View specific container logs
bc redash restart              # Restart
bc redash down                 # Stop
bc redash update               # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/redash:latest --env-file .env.redash"

# View logs
dc logs -f

# View specific container logs
dc logs -f server
dc logs -f worker scheduler

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d

# Run database migrations after update
docker exec redash-server /app/bin/docker-entrypoint manage db upgrade
```

## Troubleshooting

### Database not initialized
Run `docker exec redash-server /app/bin/docker-entrypoint create_db` on first deployment.

### Scheduled queries not running
Check both processes with `dc logs scheduler worker`. The scheduler enqueues jobs and the worker executes them.

### Login issues
Verify `REDASH_COOKIE_SECRET` is set and consistent across restarts. Changing this invalidates sessions and can prevent data source credential decryption.

### Container not healthy
Check logs with `dc logs <service>` and ensure all required environment variables are set.

### Slow queries
Consider increasing `REDASH_WEB_WORKERS` or `WORKERS_COUNT` based on load.

## Links

- [Official Documentation](https://redash.io/help/)
- [Docker Hub - Redash](https://hub.docker.com/r/redash/redash)
- [GitHub](https://github.com/getredash/redash)
