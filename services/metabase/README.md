# Metabase

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Metabase is an open-source business intelligence tool that lets you create charts and dashboards using data from various databases without writing SQL.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before switching an existing database to PostgreSQL 19.
Back up the **application** database containing questions, dashboards
and data source settings. Shut down the old application before starting one
instance of 0.66. [Metabase migrates the schema on startup](https://github.com/metabase/metabase/blob/v0.66.3.4/docs/installation-and-operation/upgrading-metabase.md).
Wait for `/api/health` and test a saved dashboard before reopening traffic.
Restore the previous application database with the previous image to roll back.

## Quick Start

**New installations only.** Keep the existing private file and database
credentials on upgrades. In a private directory, use Bash and OpenSSL to
create `.env.metabase`. This refuses to overwrite an existing regular file.

```bash
(
  set +x
  set -eC
  umask 077
  db_pass=$(openssl rand -hex 32)
  cat > .env.metabase <<EOF
COMPOSE_PROJECT_NAME=metabase
SERVICE_DOMAIN=metabase.example.com
DB_PASS=$db_pass
EOF
)
```

Set `SERVICE_DOMAIN` to your hostname. Restrict access until you finish the
initial account setup. Back up the file and choose one method.

### Using bc CLI

```bash
bc metabase up
bc metabase ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase up -d --pull always
docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | metabase-postgres | Metabase metadata storage |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| metabase | metabase/metabase | Metabase BI application |
| metabase-postgres | postgres | PostgreSQL database for Metabase metadata |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Metabase access | `metabase.example.com` |
| `DB_PASS` | PostgreSQL password | Generate with `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `metabase` |
| `DB_USER` | PostgreSQL username | `metabase` |
| `DB_NAME` | PostgreSQL database name | `metabase` |
| `METABASE_IMAGE` | Metabase image reference | See `docker-compose.yml` |
| `POSTGRES_IMAGE` | PostgreSQL image reference | See `docker-compose.yml` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `metabase_postgres_data` | PostgreSQL database files (stores Metabase configuration) |

## Post-Deployment

1. **Access Metabase**: Navigate to `https://metabase.example.com`
2. **Setup Wizard**: Complete the initial setup wizard
3. **Admin Account**: Create your first admin user
4. **Add Database**: Connect to your data sources (MySQL, PostgreSQL, etc.)
5. **Create Questions**: Start building queries and visualizations
6. **Build Dashboards**: Combine questions into dashboards

## Common Operations

### Using bc CLI

```bash
bc metabase logs -f     # View logs
bc metabase restart     # Restart
bc metabase down        # Stop
bc metabase update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d
```

## Troubleshooting

### Metabase slow to start
Metabase has a `start_period` of 60 seconds. Initial startup includes database migrations which can take time.

### Cannot connect to data sources
Ensure the target database is accessible from the Metabase container. You may need to add the database to the same Docker network.

### Memory issues
Metabase runs on the JVM. If you experience out-of-memory issues, consider limiting queries or increasing container resources.

### Container not healthy
Check logs with `dc logs metabase` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://www.metabase.com/docs/latest/)
- [Docker Hub](https://hub.docker.com/r/metabase/metabase)
- [GitHub](https://github.com/metabase/metabase)
