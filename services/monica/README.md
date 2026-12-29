# Monica

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Monica is an open-source personal relationship management (PRM) system that helps you organize interactions with your loved ones, family, and friends.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Configuration notes

**Existing MySQL 8.4 volumes** require a staged upgrade through 9.7 LTS.
Set `MYSQL_IMAGE=mysql:8.4` until you complete the
[MySQL migration checks](../../docs/MYSQL_UPGRADE.md).

Keep the existing `APP_KEY` in `.env.monica` or your private deployment secrets. If an older deployment stored the actual key in `monica.env`, copy that key into `.env.monica` before updating. New installations can use `openssl rand -hex 16`. Keep the key backed up.

### Upgrading from Apache

**Save uploads before your first update.** The previous stack stored local files inside the `monica` container. Recreating it can discard those files even when the MySQL volume is intact. Keep the same Compose project name, database credentials and `APP_KEY`. Remove any Apache `MONICA_IMAGE` override. The new stack needs a matching PHP-FPM image.

1. Schedule downtime, back up MySQL and keep the previous Compose artifact and environment file for rollback. Stop the application and copy its files into a new private backup directory. A stopped container can still be copied.

   ```bash
   docker stop monica
   mkdir -m 700 monica-files
   docker cp monica:/var/www/html/storage/app/. ./monica-files/
   ```

2. Verify the backup contains your uploads before replacing the old container. Create the new containers, restore the files and start the stack. Monica sets storage permissions during startup.

   ```bash
   docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica create --pull always
   docker cp ./monica-files/. monica:/var/www/html/storage/app/
   docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica up -d --wait
   ```

3. Sign in, open an existing contact and verify an attachment. Keep the backup until you have checked the results. If you mounted your own storage, reconcile those mounts before updating. For rollback, restore the previous stack, MySQL backup and matching files and key together.

## Quick start for new installations

Create a private `.env.monica` file with unique credentials and replace the example domain. Use the existing environment file for an upgrade. Back up the key and both passwords before starting the stack. Restrict access until you register the first account.

```bash
(
  set +x
  set -eC
  umask 077
  db_password=$(openssl rand -hex 24)
  root_password=$(openssl rand -hex 24)
  app_key=$(openssl rand -hex 16)
  cat > .env.monica <<EOF
COMPOSE_PROJECT_NAME=monica
SERVICE_DOMAIN=monica.example.com
DB_PASS=$db_password
DB_ROOT_PASS=$root_password
APP_KEY=$app_key
APP_DISABLE_SIGNUP=true
EOF
)
```

### Using bc CLI

```bash
bc monica up
bc monica ps
```

### Manual deployment

```bash
docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica up -d --pull always
docker compose -f oci://ghcr.io/beevelop/monica:latest --env-file .env.monica ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| MySQL | monica-mysql | Relationship data storage |
| Nginx | monica-web | Serve public assets and forward application requests to PHP-FPM |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| assets | monica:5.0.0-beta.5-fpm-alpine | Copy version-matched public assets, then exit |
| monica | monica:5.0.0-beta.5-fpm-alpine | Run database migrations and serve PHP-FPM on the private network |
| monica-mysql | mysql:26.10 | MySQL database |
| monica-web | nginx:1.30.9-alpine-slim | Receive HTTP on port 80 from Traefik's HTTPS entrypoint |

Dependabot tracks nginx 1.30.x security and bug fixes for Monica. When adopting a
new [stable nginx series](https://nginx.org/en/download.html), update both the
image pin and Monica's [Dependabot rule](../../.github/dependabot.yml).

## Environment Variables

### Required (.env.monica)

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Monica access | `monica.example.com` |
| `DB_PASS` | MySQL password | Generate with `openssl rand -hex 24` |
| `DB_ROOT_PASS` | MySQL root password | Generate with `openssl rand -hex 24` |

### Optional (.env.monica)

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `monica` |
| `DB_USER` | MySQL username | `monica` |
| `DB_NAME` | MySQL database name | `monica` |
| `MONICA_IMAGE` | Monica PHP-FPM image for the app and assets | `monica:5.0.0-beta.5-fpm-alpine` |
| `MONICA_NGINX_IMAGE` | Nginx image for HTTP and FastCGI | `nginx:1.30.9-alpine-slim` |
| `MYSQL_IMAGE` | MySQL image reference | `mysql:26.10` |

### Application Settings (.env.monica)

| Variable | Description | Default |
|----------|-------------|---------|
| `APP_ENV` | Environment (local/production) | `production` |
| `APP_DEBUG` | Enable debug mode | `false` |
| `APP_KEY` | 32-character encryption key | Required |
| `APP_DEFAULT_TIMEZONE` | Default timezone for new users | `UTC` |
| `APP_DISABLE_SIGNUP` | Block signups after the first account is created | `true` |
| `MAIL_DRIVER` | Mail driver (smtp/sendmail/log) | `log` |
| `MAIL_HOST` | SMTP server hostname | - |
| `MAIL_PORT` | SMTP server port | `587` |
| `MAIL_USERNAME` | SMTP username | - |
| `MAIL_PASSWORD` | SMTP password | - |
| `MAIL_ENCRYPTION` | SMTP encryption (tls/ssl/null) | `tls` |
| `CHECK_VERSION` | Check for updates | `true` |
| `2FA_ENABLED` | Enable two-factor authentication | `true` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `monica_mysql_data` | MySQL database files |
| `monica_storage` | Application storage, including uploads and sessions |
| `monica_public_assets` | Disposable public files for Nginx. Recreating the assets container clears this volume. Keep uploads in `monica_storage`. |

Monica's local disk uses `storage/app`. Only files in `storage/app/public` are served at `/storage/`.

## Post-Deployment

1. Keep the same `APP_KEY` across deployments. Changing it can make existing data unreadable.
2. Access `https://monica.example.com` on a private network.
3. Register the first user before allowing public access. With `APP_DISABLE_SIGNUP=true`, Monica accepts this first account and then closes registration.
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
Restore your original key in `.env.monica`. A new key cannot decrypt existing data. Only generate a new key for an empty installation.

### Emails not sending
Verify SMTP settings in .env.monica. Test with `MAIL_DRIVER=log` to debug without sending actual emails.

### Container not healthy
Check `dc logs monica web`. The app checks its FastCGI listener. The web container checks Laravel's `/up` route through Nginx. The `assets` container should exit successfully. Keep the web service behind Traefik's `websecure` entrypoint because the FastCGI configuration assumes HTTPS.

## Links

- [Official Documentation](https://www.monicahq.com/docs)
- [Docker Hub](https://hub.docker.com/_/monica)
- [GitHub](https://github.com/monicahq/monica)
