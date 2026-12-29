# Keycloak

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Keycloak is an open-source identity and access management solution providing single sign-on (SSO), user federation, identity brokering, and social login.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

The existing `KEYCLOAK_USER` and `KEYCLOAK_PASSWORD` variables now populate the bootstrap admin settings. They apply during initial setup. Readiness uses the internal management interface on port 9000.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before switching an existing database to PostgreSQL 18.
[Keycloak 26.8.4 supports PostgreSQL 14 through 18](https://github.com/keycloak/keycloak/blob/26.8.4/docs/guides/server/templates/databases.adoc).
Use PostgreSQL 18 for this upgrade.

Preserve the realm database and custom providers. The
[26.8.3 migration](https://github.com/keycloak/keycloak/blob/26.8.4/model/storage-private/src/main/java/org/keycloak/migration/migrators/MigrateTo26_8_3.java)
records key sizes on existing generated AES providers. Allow Keycloak to run
the migration before editing providers. Check realm login, token refresh and
discovery URLs through Traefik. Bootstrap credentials do not reset an
existing administrator.

## Quick Start

**New installations only.** Keep the existing PostgreSQL credentials and realm
data on upgrades. The bootstrap password cannot reset an existing admin
account.

In a private deployment directory, use Bash and OpenSSL to create `.env.keycloak`.
The command refuses to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  db_password=$(openssl rand -hex 32)
  admin_password=$(openssl rand -hex 24)
  cat > .env.keycloak <<EOF
COMPOSE_PROJECT_NAME=keycloak
SERVICE_DOMAIN=keycloak.example.com
POSTGRES_PASS=$db_password
KEYCLOAK_USER=admin
KEYCLOAK_PASSWORD=$admin_password
EOF
)
```

Set `SERVICE_DOMAIN` to your domain before starting.
Back up the file securely and choose one deployment method below.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
bc keycloak up
bc keycloak ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/keycloak:latest --env-file .env.keycloak up -d --pull always
docker compose -f oci://ghcr.io/beevelop/keycloak:latest --env-file .env.keycloak ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | keycloak-postgres | Identity data storage |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| keycloak | quay.io/keycloak/keycloak | Keycloak identity server |
| keycloak-postgres | postgres | PostgreSQL database |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Keycloak access | `keycloak.example.com` |
| `POSTGRES_PASS` | PostgreSQL password | Generated in the quick start |
| `KEYCLOAK_USER` | Keycloak admin username | `admin` |
| `KEYCLOAK_PASSWORD` | Keycloak admin password | Generated in the quick start |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `keycloak` |
| `POSTGRES_DB` | PostgreSQL database name | `keycloak` |
| `POSTGRES_USER` | PostgreSQL username | `keycloak` |
| `KEYCLOAK_IMAGE` | Keycloak image reference | See `docker-compose.yml` |
| `POSTGRES_IMAGE` | PostgreSQL image reference | See `docker-compose.yml` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `keycloak_postgres_data` | PostgreSQL database files |

## Post-Deployment

1. Open the admin console at your configured hostname. Sign in with
   `KEYCLOAK_USER` and `KEYCLOAK_PASSWORD` from the private file.
2. In the `master` realm, create a named permanent administrator and grant
   the required administrative roles. Verify access in a separate session.
3. Use the permanent account to delete the
   [temporary bootstrap administrator](https://www.keycloak.org/server/bootstrap-admin-recovery).
   Keep the private bootstrap values protected in case of reinitialization.
4. Create a separate realm for applications. Configure OAuth2 or OIDC
   clients and any required identity providers there.

## Common Operations

### Using bc CLI

```bash
bc keycloak logs -f     # View logs
bc keycloak restart     # Restart
bc keycloak down        # Stop
bc keycloak update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/keycloak:latest --env-file .env.keycloak"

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

### Keycloak not starting
Keycloak has a `start_period` of 90 seconds. Wait for the container to become healthy. Check logs with `docker logs keycloak`.

### Cannot access admin console
Ensure `KC_PROXY_HEADERS=xforwarded` is set (default in this configuration) when running behind a reverse proxy like Traefik.

### Database connection errors
Verify PostgreSQL is running and healthy: `docker logs keycloak-postgres`

### Container not healthy
Check logs with `dc logs keycloak` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://www.keycloak.org/documentation)
- [Keycloak Guides](https://www.keycloak.org/guides)
- [GitHub](https://github.com/keycloak/keycloak)
