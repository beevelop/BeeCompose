# Weblate

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Web-based continuous localization platform with tight version control integration, quality checks, and translation memory.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before switching an existing database to PostgreSQL 19.
Drain queued tasks before recreating Redis. This stack has no named
Redis volume. Keep the Weblate data volume and database backup together.
Check a repository update and translation task after restarting the workers.

Earlier versions passed `ADMIN_PASSWORD` and `SECRET_KEY` under unused names.
Keep `WEBLATE_ADMIN_PASSWORD` unset for an existing administrator. Preserve
any active `WEBLATE_SECRET_KEY` or leave it unset if Weblate generated its
key in the data volume. Review mail settings and registration policy before
restarting.

## Quick Start

**New installations only.** Keep the existing database credentials, admin
account and application key on upgrades. The stack reads `.env.weblate` for
both deployment methods. Transfer your mail and registration settings there
if you followed the earlier two-file instructions.

In a private deployment directory, use Bash and OpenSSL to create `.env.weblate`.
The command refuses to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  db_password=$(openssl rand -hex 32)
  admin_password=$(openssl rand -hex 24)
  cat > .env.weblate <<EOF
COMPOSE_PROJECT_NAME=weblate
SERVICE_DOMAIN=weblate.example.com
DB_PASS=$db_password
WEBLATE_ADMIN_PASSWORD=$admin_password
WEBLATE_ADMIN_NAME=admin
WEBLATE_ADMIN_EMAIL=admin@example.com
REGISTRATION_OPEN=False
WEBLATE_EMAIL=noreply@example.com
EMAIL_HOST=
EMAIL_HOST_USER=
EMAIL_HOST_PASSWORD=
EMAIL_PORT=587
EOF
)
```

Set `SERVICE_DOMAIN`, `WEBLATE_ADMIN_EMAIL` and `WEBLATE_EMAIL` to your own
values. Enter your SMTP settings before sending notifications. Leave public
registration disabled unless you explicitly want it.
Back up the file securely and choose one deployment method below.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
bc weblate up
bc weblate ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/weblate:latest --env-file .env.weblate up -d --pull always
docker compose -f oci://ghcr.io/beevelop/weblate:latest --env-file .env.weblate ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | weblate-postgres | Primary database |
| Redis | weblate-redis | Caching and task queue |
| Memcached | weblate-memcached | Session caching |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| weblate | weblate/weblate:2026.12.2.0 | Translation management web application |
| weblate-postgres | postgres | PostgreSQL database |
| weblate-redis | redis | Caching and task queue |
| weblate-memcached | memcached:1.6-alpine | Session caching |

## Environment Variables

### Required (.env.weblate)

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Weblate | `weblate.example.com` |
| `DB_PASS` | PostgreSQL password | Generated in the quick start |

### Optional (.env.weblate)

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `weblate` |
| `DB_NAME` | PostgreSQL database name | `weblate` |
| `DB_USER` | PostgreSQL username | `weblate` |
| `WEBLATE_SECRET_KEY` | Optional Django secret override | Generated in the data volume |
| `WEBLATE_ADMIN_PASSWORD` | Resets the admin password on every start when set | Unset |
| `WEBLATE_ADMIN_EMAIL` | Admin email address | `admin@example.com` |
| `WEBLATE_ADMIN_NAME` | Admin display name | `admin` |
| `WEBLATE_EMAIL` | Outgoing email address | `noreply@example.com` |
| `WEBLATE_DEBUG` | Enable debug mode | `0` |
| `WEBLATE_LOCK_DOWN` | Lock down public access | `false` |
| `REGISTRATION_OPEN` | Allow public registration | `True` |
| `EMAIL_HOST` | SMTP server hostname | `localhost` |
| `EMAIL_HOST_USER` | SMTP username | - |
| `EMAIL_HOST_PASSWORD` | SMTP password | - |
| `EMAIL_PORT` | SMTP port | `587` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `weblate_postgres_data` | PostgreSQL database files |
| `weblate_app_data` | Weblate data (repos, media, cache) |

## Post-Deployment

1. **Wait for initialization** - First startup takes several minutes (migrations, search index)
2. **Access Weblate** at `https://weblate.example.com`
3. Sign in as `admin` with the temporary password from `.env.weblate` and
   change it in Weblate. Store the new password in your password manager.
4. **Remove `WEBLATE_ADMIN_PASSWORD` from `.env.weblate`** and unset it in
   your shell. Reapply the same `up` command so Compose recreates the
   container without the override. Verify that the new password works.
   Leaving the override in place resets the password on each start.
5. Check that public signup is closed and test outbound email before
   inviting translators.

### Initial Setup Checklist

- [ ] Configure SMTP for email notifications
- [ ] Set up Git/SSH keys for repository access
- [ ] Create translation projects and components
- [ ] Configure quality checks and review workflow
- [ ] Set up backup schedule for data volume

## Common Operations

### Using bc CLI

```bash
bc weblate logs -f     # View logs
bc weblate restart     # Restart
bc weblate down        # Stop
bc weblate update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/weblate:latest --env-file .env.weblate"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d

# Run management command
dc exec weblate weblate migrate
```

## Troubleshooting

### Slow startup
First boot can take 2-5 minutes for database migrations and search index creation. Check progress with:
```bash
dc logs -f weblate
```

### Email not sending
Verify SMTP settings in `.env.weblate` and test with:
```bash
dc exec weblate weblate sendtestemail admin@example.com
```

### Git push/pull failures
Verify the Git host's fingerprint against its published keys before accepting it. Test GitHub access from the container.
```bash
dc exec weblate ssh -T git@github.com
```

### Container not healthy
Check logs with `dc logs weblate` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://docs.weblate.org/)
- [Docker Hub](https://hub.docker.com/r/weblate/weblate)
- [GitHub](https://github.com/WeblateOrg/weblate)
