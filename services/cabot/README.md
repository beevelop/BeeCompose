# Cabot

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Self-hosted monitoring and alerting platform that checks services and sends alerts via email, SMS, or chat integrations.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Database and access

Use a URL-safe `DB_PASS` generated with `openssl rand -hex 32`. New database
volumes use password authentication. On existing volumes set the PostgreSQL
role password and review `pg_hba.conf` separately. Changing the environment
alone does not remove existing trust rules. Use Traefik for HTTP access.
Port 5000 is now internal to the stack.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before changing database majors. Drain Celery jobs and stop producers
before replacing the broker. The bundled broker has no named data volume.
For an external persistent cluster, follow the [RabbitMQ upgrade path](https://www.rabbitmq.com/docs/4.4/upgrade)
through 4.2 before a rolling transition from 3.13 to 4.4.

Generate a distinct `RABBITMQ_PASS` with `openssl rand -hex 32`. Remove
any previous `CELERY_BROKER_URL` using guest credentials to use the bundled
broker. The new `cabot` account is created only on an empty broker. For
reused storage, provision the account and permissions on the default vhost
before changing clients. Verify a test notification and periodic check.

Cabot 0.11.16 uses Celery 4.2 and Kombu 4.2. The internal RabbitMQ config
explicitly permits [transient non-exclusive queues](https://www.rabbitmq.com/docs/4.4/queues)
for worker discovery and replies. RabbitMQ 4.4 otherwise rejects the
worker's queue declarations. Keep the broker private and revisit this
compatibility setting before upgrading the broker again. The worker probe
requires an actual Celery ping reply.

## Quick Start

**New installations only.** Keep your Django secret, database password
and broker credentials on upgrades. The two passwords below use hexadecimal
characters so Cabot can use them in connection URLs.

In a private deployment directory, use Bash and OpenSSL to create `.env.cabot`.
The command refuses to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  db_password=$(openssl rand -hex 32)
  broker_password=$(openssl rand -hex 32)
  django_secret=$(openssl rand -hex 32)
  cat > .env.cabot <<EOF
COMPOSE_PROJECT_NAME=cabot
SERVICE_DOMAIN=cabot.example.com
DB_PASS=$db_password
RABBITMQ_PASS=$broker_password
DJANGO_SECRET_KEY=$django_secret
ADMIN_EMAIL=admin@example.com
CABOT_FROM_EMAIL=cabot@example.com
EMAIL_HOST=
EMAIL_USER=
EMAIL_PASSWORD=
EMAIL_PORT=587
EMAIL_USE_TLS=1
EOF
)
```

Set `SERVICE_DOMAIN` and both email addresses. Enter the real SMTP settings
for email alerts. The bundled broker and database use the generated passwords
without separate URL overrides.
Back up the file securely and choose one deployment method below.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
bc cabot up
bc cabot ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/cabot:latest --env-file .env.cabot up -d --pull always
docker compose -f oci://ghcr.io/beevelop/cabot:latest --env-file .env.cabot ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | cabot-postgres | Primary database |
| RabbitMQ | cabot-rabbitmq | Celery message broker |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| cabot-web | cabotapp/cabot | Web interface and API |
| cabot-worker | cabotapp/cabot | Celery worker for background tasks |
| cabot-beat | cabotapp/cabot | Celery beat for scheduled checks |
| cabot-postgres | postgres | PostgreSQL database |
| cabot-rabbitmq | rabbitmq | Message broker for Celery |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Cabot access | `cabot.example.com` |
| `ADMIN_EMAIL` | Admin notification email | `admin@example.com` |
| `CABOT_FROM_EMAIL` | Alert sender email address | `cabot@example.com` |
| `DJANGO_SECRET_KEY` | Django secret key | Generated in the quick start |
| `DB_PASS` | URL-safe password for the bundled PostgreSQL role | Generated in the quick start |
| `RABBITMQ_PASS` | Password for the bundled RabbitMQ user | Generate with `openssl rand -hex 32` |

### Email Configuration

| Variable | Description | Example |
|----------|-------------|---------|
| `EMAIL_HOST` | SMTP server hostname | `smtp.example.com` |
| `EMAIL_USER` | SMTP username | `noreply@example.com` |
| `EMAIL_PASSWORD` | SMTP password | Your SMTP provider credential |
| `EMAIL_PORT` | SMTP port | `587` |
| `EMAIL_USE_TLS` | Enable TLS (`1` or `0`) | `1` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `WWW_HTTP_HOST` | Public hostname | `SERVICE_DOMAIN` |
| `DATABASE_URL` | PostgreSQL connection override | `postgres://postgres:<DB_PASS>@postgres:5432/postgres` |
| `CELERY_BROKER_URL` | External broker override | `amqp://cabot:<RABBITMQ_PASS>@rabbitmq:5672//` |
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `cabot` |
| `WWW_SCHEME` | URL scheme | `https` |
| `CABOT_PLUGINS_ENABLED` | Enabled alert plugins | `cabot_alert_twilio,cabot_alert_email,cabot_alert_slack` |
| `DJANGO_SETTINGS_MODULE` | Django settings module | `cabot.settings` |
| `LOG_FILE` | Log file path | `/dev/null` |
| `HTTP_USER_AGENT` | User agent for HTTP checks | `Cabot` |

### Optional Integrations

These application settings require a custom Compose configuration. The
published stack does not forward these keys from `.env.cabot`.

| Variable | Description |
|----------|-------------|
| `CALENDAR_ICAL_URL` | iCal URL for on-call rotation sync |
| `GRAPHITE_API` | Graphite server URL |
| `GRAPHITE_USER` | Graphite username |
| `GRAPHITE_PASS` | Graphite password |
| `GRAPHITE_FROM` | Graphite time range (default: `-10minute`) |
| `HIPCHAT_ALERT_ROOM` | HipChat room name/ID |
| `HIPCHAT_API_KEY` | HipChat API key |
| `JENKINS_API` | Jenkins server URL |
| `JENKINS_USER` | Jenkins username |
| `JENKINS_PASS` | Jenkins password |
| `TWILIO_ACCOUNT_SID` | Twilio account SID |
| `TWILIO_AUTH_TOKEN` | Twilio auth token |
| `TWILIO_OUTGOING_NUMBER` | Twilio phone number |
| `AUTH_LDAP` | Enable LDAP auth (`true`/`false`) |
| `AUTH_LDAP_SERVER_URI` | LDAP server URI |
| `AUTH_LDAP_BIND_DN` | LDAP bind DN |
| `AUTH_LDAP_BIND_PASSWORD` | LDAP bind password |
| `AUTH_LDAP_USER_SEARCH` | LDAP user search base |

## Volumes

| Volume | Purpose |
|--------|---------|
| `postgres_data` | PostgreSQL database storage |

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 5000 | HTTP | Internal only |

## Post-Deployment

1. **Access Cabot** at `https://cabot.example.com`

2. **Create admin user**:
   ```bash
   docker exec -it cabot-web cabot createsuperuser
   ```

3. **Configure services**:
   - Add services to monitor via the web interface
   - Configure HTTP checks, ping checks, or Graphite metrics
   - Set up alert policies and on-call schedules

4. **Set up alerting**:
   - Configure email settings for notifications
   - Optionally set up Twilio for SMS/voice alerts
   - Integrate with Slack for chat notifications

## Common Operations

### Using bc CLI

```bash
bc cabot logs -f        # View logs
bc cabot logs -f web    # View specific service logs
bc cabot restart        # Restart
bc cabot down           # Stop
bc cabot update         # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/cabot:latest --env-file .env.cabot"

# View logs
dc logs -f

# View specific service logs
dc logs -f web

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d

# Run Django management commands
docker exec -it cabot-web cabot help
```

## Troubleshooting

### Web interface not loading
Check that PostgreSQL and RabbitMQ are healthy before the web container starts. View logs with `dc logs postgres rabbitmq`.

### Alerts not sending
Verify email configuration. Check worker logs with `dc logs worker` for errors.

### Checks not running
Ensure the beat container is running: `dc logs beat`. Check that `CELERY_BROKER_URL` is correct.

### Container not healthy
Check logs with `dc logs <service>` and ensure all required environment variables are set.

## Links

- [Cabot Documentation](https://cabotapp.com/qs/quickstart.html)
- [Cabot on Docker Hub](https://hub.docker.com/r/cabotapp/cabot)
- [Cabot GitHub](https://github.com/arachnys/cabot)
