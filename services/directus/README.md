# Directus

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Directus is an open-source data platform that wraps any SQL database with a real-time GraphQL+REST API, intuitive admin app, and customizable data studio.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

**Existing MySQL 8.4 volumes** require a staged upgrade through 9.7 LTS.
Set `MYSQL_IMAGE=mysql:8.4` until you complete the
[MySQL migration checks](../../docs/MYSQL_UPGRADE.md).

Set `DIRECTUS_SECRET` to a persistent random value generated with `openssl rand -hex 32`. Preserve the same value across restarts. `DB_HOST` defaults to the bundled MySQL service.

### Directus 12.8 upgrades

Save any custom MCP system prompt before startup. The migration removes the
stored prompt and the corresponding tool. MCP remains opt-in. This stack
keeps MCP OAuth disabled unless you explicitly set `MCP_OAUTH_ENABLED=true`.
For an existing OAuth deployment, carry forward its intended setting and
verify the public HTTPS domain before restarting. Review the
[12.8 release notes](https://github.com/directus/directus/releases/tag/v12.8.0)
for MCP client headers and changed flow permissions. Test flows touching
users, roles, files and notifications on a copy before upgrading.

## Quick Start

**New installations only.** Keep the existing MySQL credentials and
`DIRECTUS_SECRET` on upgrades. The admin settings only create the initial
account.

In a private deployment directory, use Bash and OpenSSL to create `.env.directus`.
The command refuses to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  admin_password=$(openssl rand -hex 24)
  db_password=$(openssl rand -hex 32)
  root_password=$(openssl rand -hex 32)
  secret=$(openssl rand -hex 32)
  cat > .env.directus <<EOF
COMPOSE_PROJECT_NAME=directus
SERVICE_DOMAIN=directus.example.com
ADMIN_EMAIL=admin@example.com
ADMIN_PASSWORD=$admin_password
DB_PASS=$db_password
DB_ROOT_PASS=$root_password
DIRECTUS_SECRET=$secret
EOF
)
```

Set `SERVICE_DOMAIN` and `ADMIN_EMAIL` to your own values before starting.
Back up the file securely and choose one deployment method below.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
bc directus up
bc directus ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/directus:latest --env-file .env.directus up -d --pull always
docker compose -f oci://ghcr.io/beevelop/directus:latest --env-file .env.directus ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| MySQL | directus-mysql | Data storage |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| directus | directus/directus:12.8.0 | Headless CMS / Data Platform |
| directus-mysql | mysql:26.10 | MySQL database backend |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Traefik routing | `directus.example.com` |
| `DIRECTUS_SECRET` | Persistent signing secret | Generate with `openssl rand -hex 32` |
| `ADMIN_EMAIL` | Admin user email address | `admin@example.com` |
| `ADMIN_PASSWORD` | Admin user password | Generated in the quick start |
| `DB_PASS` | MySQL user password | Generated in the quick start |
| `DB_ROOT_PASS` | MySQL root password | Generated in the quick start |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `directus` |
| `MCP_OAUTH_ENABLED` | Allow OAuth for the optional MCP server | `false` |
| `MYSQL_IMAGE` | Bundled database image | `mysql:26.10` |
| `DB_USER` | MySQL database user | `directus` |
| `DB_NAME` | MySQL database name | `directus` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `directus_uploads` | User uploaded files and assets |
| `directus_extensions` | Custom extensions and hooks |
| `mysql_data` | MySQL database persistence |

## Post-Deployment

1. **Access the Admin Panel**: Navigate to `https://directus.example.com`
2. **Login**: Use the `ADMIN_EMAIL` and `ADMIN_PASSWORD` credentials
3. **Create Collections**: Start building your data model through the admin interface
4. **Configure Roles**: Set up roles and permissions for API access
5. **Generate API Token**: Create static tokens for external integrations

## Common Operations

### Using bc CLI

```bash
bc directus logs -f     # View logs
bc directus restart     # Restart
bc directus down        # Stop
bc directus update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/directus:latest --env-file .env.directus"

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

### Database connection failed
Ensure the MySQL container is healthy before Directus starts. Check MySQL logs:
```bash
dc logs directus-mysql
```

### Admin login not working
Verify `ADMIN_EMAIL` and `ADMIN_PASSWORD` are correctly set. These are only used during initial setup.

### Container not healthy
Check logs with `dc logs directus` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://docs.directus.io/)
- [Docker Hub](https://hub.docker.com/r/directus/directus)
- [GitHub](https://github.com/directus/directus)
