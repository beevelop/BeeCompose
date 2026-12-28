# Monica

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Monica is an open-source personal relationship management (PRM) system that helps you organize interactions with your loved ones, family, and friends.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

**Existing MySQL 8.4 volumes** require a staged upgrade through 9.7 LTS.
Set `MYSQL_IMAGE=mysql:8.4` until you complete the
[MySQL migration checks](../../docs/MYSQL_UPGRADE.md).

Before upgrading, copy your existing encryption key from `monica.env` into `.env.monica` as `APP_KEY`. New installations can use `openssl rand -hex 16`. Keep the key backed up. Set `APP_DISABLE_SIGNUP=false` temporarily for first registration on a private network.

## Quick Start

### Using bc CLI (Recommended)

```bash
# 1. Create environment file
cat > .env.monica << 'EOF'
COMPOSE_PROJECT_NAME=monica
SERVICE_DOMAIN=monica.example.com
DB_PASS=Swordfish
DB_ROOT_PASS=Swordfish
APP_KEY=replace_with_32_random_chars_now
APP_DISABLE_SIGNUP=true
EOF

# 2. Deploy
bc monica up

# 3. Check status
bc monica ps
```

> **Note:** Install the bc CLI with: `curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash`

### Manual Deployment

```bash
# 1. Create environment file
cat > .env.monica << 'EOF'
COMPOSE_PROJECT_NAME=monica
SERVICE_DOMAIN=monica.example.com
DB_PASS=Swordfish
DB_ROOT_PASS=Swordfish
APP_KEY=replace_with_32_random_chars_now
APP_DISABLE_SIGNUP=true
EOF

# 2. Deploy from GHCR
docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica up -d --pull always

# 3. Check status
docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.24+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| MySQL | monica-mysql | Relationship data storage |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| monica | monica:5.0.0-beta.5-apache | Monica PRM application |
| monica-mysql | mysql:26.10 | MySQL database |

## Environment Variables

### Required (.env)

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Monica access | `monica.example.com` |
| `DB_PASS` | MySQL password | `Swordfish` |
| `DB_ROOT_PASS` | MySQL root password | `Swordfish` |

### Optional (.env)

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `monica` |
| `DB_USER` | MySQL username | `monica` |
| `DB_NAME` | MySQL database name | `monica` |
| `MONICA_IMAGE` | Monica image reference | `monica:5.0.0-beta.5-apache` |
| `MYSQL_IMAGE` | MySQL image reference | `mysql:26.10` |

### Application Settings (.env.monica)

| Variable | Description | Default |
|----------|-------------|---------|
| `APP_ENV` | Environment (local/production) | `production` |
| `APP_DEBUG` | Enable debug mode | `false` |
| `APP_KEY` | 32-character encryption key | Required |
| `APP_DEFAULT_TIMEZONE` | Default timezone for new users | `UTC` |
| `APP_DISABLE_SIGNUP` | Disable public registration | `true` |
| `MAIL_DRIVER` | Mail driver (smtp/sendmail/log) | `log` |
| `MAIL_HOST` | SMTP server hostname | - |
| `MAIL_PORT` | SMTP server port | `587` |
| `MAIL_USERNAME` | SMTP username | - |
| `MAIL_PASSWORD` | SMTP password | - |
| `MAIL_ENCRYPTION` | SMTP encryption (tls/ssl/null) | `tls` |
| `CHECK_VERSION` | Check for updates | `true` |
| `2FA_ENABLED` | Enable two-factor authentication | `true` |
| `DEFAULT_FILESYSTEM` | File storage (public/s3) | `public` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `monica_mysql_data` | MySQL database files |

## Post-Deployment

1. Keep the same `APP_KEY` across deployments. Changing it can make existing data unreadable.
2. Access `https://monica.example.com` on a private network.
3. For first registration, temporarily set `APP_DISABLE_SIGNUP=false`, recreate the application and register the user. Reapply `true` and recreate before exposing it.
4. Configure SMTP for reminders and notifications, then check your timezone.

## Common Operations

### Using bc CLI

```bash
bc monica logs -f     # View logs
bc monica restart     # Restart
bc monica down        # Stop
bc monica update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica"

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

### Monica not starting
Monica has a `start_period` of 60 seconds. Check logs with `docker logs monica`.

### Database connection errors
Ensure MySQL is healthy: `docker logs monica-mysql`. The MySQL container has a 30-second start period.

### Missing APP_KEY error
Generate a 32-character key and add it to .env.monica. The key is required for encryption.

### Emails not sending
Verify SMTP settings in .env.monica. Test with `MAIL_DRIVER=log` to debug without sending actual emails.

### Container not healthy
Check logs with `dc logs monica` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://www.monicahq.com/docs)
- [Docker Hub](https://hub.docker.com/_/monica)
- [GitHub](https://github.com/monicahq/monica)
