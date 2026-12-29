# Jira Software

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Atlassian Jira Software is a proprietary issue tracking and project management tool for agile teams.

## Jira 11.3.15

[Atlassian’s patch release](https://confluence.atlassian.com/jirasoftware/issues-resolved-in-11-3-15-1904149755.html)
includes Tomcat 10.1.62, which addresses CVE-2026-118028. Keep the existing
UBI 9, JDK 21 and PostgreSQL 17 settings. If you pin `JIRA_IMAGE`, update
the pin in your deployment env file to pick up the patch. Check installed
apps and test sign-in and issue editing after the upgrade.

## PostgreSQL compatibility

[Jira 11.3 supported platforms](https://confluence.atlassian.com/display/ADMINJIRASERVER113/Supported+platforms)
list PostgreSQL 17 as the highest supported major. Stay on 17 when changing
`POSTGRES_IMAGE`. Moving from 17-alpine to the 17.12 patch uses the same
data directory. Back up the database and application home together before
upgrading. Preserve the existing database name, user and password. Changing
the env file alone cannot reset credentials in a populated volume.

The app waits for the `postgresql` readiness probe. Verify the connection
using the application after startup, since the probe only checks that
PostgreSQL accepts connections.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Quick Start

**New installations only.** Keep the existing private file and database
credentials on upgrades. In a private directory, use Bash and OpenSSL to
create `.env.jira`. This refuses to overwrite an existing regular file.

```bash
(
  set +x
  set -eC
  umask 077
  postgres_pass=$(openssl rand -hex 32)
  cat > .env.jira <<EOF
COMPOSE_PROJECT_NAME=jira
SERVICE_DOMAIN=jira.example.com
POSTGRES_PASS=$postgres_pass
EOF
)
```

Set `SERVICE_DOMAIN` to your hostname. Restrict access until you finish the
initial account setup. Back up the file and choose one method.

### Using bc CLI

```bash
bc jira up
bc jira ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/jira:latest --env-file .env.jira up -d --pull always
docker compose -f oci://ghcr.io/beevelop/jira:latest --env-file .env.jira ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))
- Minimum 4GB RAM recommended for Jira

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | jira-postgres | Issue tracking data storage |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| jira | atlassian/jira-software | Jira Software application |
| jira-postgres | postgres:17.12-alpine | PostgreSQL database |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Jira access | `jira.example.com` |
| `POSTGRES_PASS` | PostgreSQL password | Generate with `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `jira` |
| `POSTGRES_USER` | PostgreSQL username | `jira` |
| `POSTGRES_DB` | PostgreSQL database name | `jira` |
| `JVM_MINIMUM_MEMORY` | JVM minimum heap size | `1024m` |
| `JVM_MAXIMUM_MEMORY` | JVM maximum heap size | `2048m` |
| `JIRA_IMAGE` | Jira Software image reference | `atlassian/jira-software:11.3.15-ubi9-jdk21` |
| `POSTGRES_IMAGE` | PostgreSQL image reference | `postgres:17.12-alpine` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `jira_app_data` | Jira application data and attachments |
| `jira_postgres_data` | PostgreSQL database files |

## Post-Deployment

1. **Access Jira**: Navigate to `https://jira.example.com`
2. **Setup Wizard**: Complete the initial setup wizard
3. **License**: Enter your Jira Software license key (trial or purchased from Atlassian)
4. **Administrator Account**: Create your first admin user
5. **Initial Configuration**: Configure mail server, LDAP, and other integrations as needed

## Common Operations

### Using bc CLI

```bash
bc jira logs -f     # View logs
bc jira restart     # Restart
bc jira down        # Stop
bc jira update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/jira:latest --env-file .env.jira"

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

### Jira takes a long time to start
Jira has a `start_period` of 180 seconds. This is normal for initial startup as it needs to initialize the database and build indexes.

### Out of memory errors
Increase `JVM_MAXIMUM_MEMORY` in your environment file. Recommended minimum is 2GB for production use.

### Database connection issues
Ensure PostgreSQL container is healthy before Jira starts. Check with `docker logs jira-postgres`.

### Container not healthy
Check logs with `dc logs jira` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://confluence.atlassian.com/jirasoftware)
- [Docker Hub](https://hub.docker.com/r/atlassian/jira-software)
- [Atlassian Support](https://support.atlassian.com/jira-software-cloud/)
