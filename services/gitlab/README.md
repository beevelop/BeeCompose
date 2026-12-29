# GitLab

> **OCI Artifact** - Deploy directly from GitHub Container Registry

GitLab is a complete DevOps platform delivered as a single application. It provides Git repository management, CI/CD pipelines, issue tracking, code review, and much more.

## Preserve the encrypted settings key before recreating GitLab

**Existing deployments** need a private backup of the running container's
`/home/git/gitlab/config/secrets.yml` alongside the database and volume backups.
Older stacks did not forward `GITLAB_SECRETS_ENCRYPTED_SETTINGS_KEY_BASE`.
GitLab can generate a key inside the container, outside the data volume.
[Upstream warns that replacing the container can lose this key](https://github.com/sameersbn/docker-gitlab/blob/19.7.0/README.md#L2890).

Before recreating the container, set `GITLAB_SECRETS_ENCRYPTED_SETTINGS_KEY_BASE`
in your private `.env.gitlab` to the **exact existing** `encrypted_settings_key_base`
value. Keep all other secrets unchanged. If you use encrypted settings and
cannot recover the key, restore it from a trusted backup before proceeding.
A new key cannot decrypt existing settings.

## Upgrading from 19.1 to 19.7

**Do not jump directly from 19.1 to 19.7 on an existing volume.** Follow
[GitLab's required upgrade stops](https://docs.gitlab.com/update/upgrade_paths/).
Use the latest patch of 19.2, then 19.5, then 19.7. For each stop, set
`GITLAB_IMAGE` to the corresponding full `sameersbn/gitlab` reference and
wait for all background migrations to finish before proceeding.

1. Save all secrets, SSH keys, repositories and uploads. Verify a full backup
   by restoring it with the original GitLab version on an isolated host.
   Check available space because backups now include builds and artifacts
   unless you explicitly set `GITLAB_BACKUP_SKIP`.
2. Pin `POSTGRES_IMAGE=kkimurak/sameersbn-postgresql:17` and
   `REDIS_IMAGE=redis:7-alpine` while upgrading GitLab. Preserve the existing
   database name and all application secret values.
3. Upgrade one data store at a time. [GitLab 19 supports PostgreSQL 17 and
   18](https://docs.gitlab.com/install/requirements/#postgresql).
   Use a new volume and tested logical restore for 18. This image uses
   `DB_*` variables and mounts the parent directory. Verify `pg_trgm` and
   `btree_gist` after restoring. Drain Sidekiq before switching Redis and
   keep its original volume for rollback.
4. Verify readiness, a clone over SSH, email delivery, a background job and
   the next backup. Roll back with the original images and matching snapshots.

The [19.7 image](https://github.com/sameersbn/docker-gitlab/tree/19.7.0)
uses Puma. Replace any legacy Unicorn tuning with the per-worker limit in
MB. For port 587 use STARTTLS and remove any old `SMTP_TLS=true` setting.
For implicit TLS set `SMTP_PORT=465`, `SMTP_TLS=true` and `SMTP_STARTTLS=false`.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Quick Start

**New installations only.** Preserve the database credentials and all
application secrets on upgrades. Replacing these keys can make stored data
unreadable.

In a private deployment directory, use Bash and OpenSSL to create `.env.gitlab`.
The command refuses to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  db_password=$(openssl rand -hex 32)
  root_password=$(openssl rand -hex 24)
  db_key=$(openssl rand -hex 32)
  secret_key=$(openssl rand -hex 32)
  otp_key=$(openssl rand -hex 32)
  settings_key=$(openssl rand -hex 32)
  primary_key=$(openssl rand -hex 16)
  deterministic_key=$(openssl rand -hex 16)
  salt=$(openssl rand -hex 16)
  cat > .env.gitlab <<EOF
COMPOSE_PROJECT_NAME=gitlab
SERVICE_DOMAIN=gitlab.example.com
DB_PASS=$db_password
GITLAB_ROOT_PASSWORD=$root_password
GITLAB_SECRETS_DB_KEY_BASE=$db_key
GITLAB_SECRETS_SECRET_KEY_BASE=$secret_key
GITLAB_SECRETS_OTP_KEY_BASE=$otp_key
GITLAB_SECRETS_ENCRYPTED_SETTINGS_KEY_BASE=$settings_key
GITLAB_SECRETS_ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=["$primary_key"]
GITLAB_SECRETS_ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=["$deterministic_key"]
GITLAB_SECRETS_ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=$salt
EOF
)
```

Set `SERVICE_DOMAIN` to your domain before starting.
Back up the file securely and choose one deployment method below.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
bc gitlab up
bc gitlab ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/gitlab:latest --env-file .env.gitlab up -d --pull always
docker compose -f oci://ghcr.io/beevelop/gitlab:latest --env-file .env.gitlab ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))
- Minimum 4GB RAM recommended

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| PostgreSQL | gitlab-postgres | Primary database (kkimurak/sameersbn-postgresql) |
| Redis | gitlab-redis | Cache and session store |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| gitlab | sameersbn/gitlab:19.7.0 | GitLab application server |
| gitlab-postgres | kkimurak/sameersbn-postgresql:18 | PostgreSQL database |
| gitlab-redis | redis:8-alpine | Redis cache and session store |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Traefik routing | `gitlab.example.com` |
| `DB_PASS` | PostgreSQL database password | Generated in the quick start |
| `PG_MAX_LOCKS_PER_TRANSACTION` | PostgreSQL lock allowance for GitLab schema imports | `128` |
| `GITLAB_ROOT_PASSWORD` | Initial root password | Generated in the quick start |
| `GITLAB_SECRETS_DB_KEY_BASE` | 64-char hex key for database encryption | Generate with `openssl rand -hex 32` |
| `GITLAB_SECRETS_SECRET_KEY_BASE` | 64-char hex key for session secrets | Generate with `openssl rand -hex 32` |
| `GITLAB_SECRETS_OTP_KEY_BASE` | 64-char hex key for OTP encryption | Generate with `openssl rand -hex 32` |
| `GITLAB_SECRETS_ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY` | JSON array of key(s) for ActiveRecord encryption (GitLab 19+) | `["<32-char-key>"]` (generate with `openssl rand -hex 16`) |
| `GITLAB_SECRETS_ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY` | JSON array of key(s) for deterministic encryption (GitLab 19+) | `["<32-char-key>"]` (generate with `openssl rand -hex 16`) |
| `GITLAB_SECRETS_ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT` | Salt string for key derivation (GitLab 19+) | `<32-char-salt>` (generate with `openssl rand -hex 16`) |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `gitlab` |
| `GITLAB_SECRETS_ENCRYPTED_SETTINGS_KEY_BASE` | Persistent key for encrypted settings. Generate once for a new installation and retain on upgrades. | Unset. GitLab may generate a key locally. |
| `TZ` | System timezone | `Europe/Berlin` |
| `GITLAB_TIMEZONE` | GitLab application timezone | `Berlin` |
| `DB_NAME` | PostgreSQL database name | `gitlabhq_production` |
| `DB_USER` | PostgreSQL database user | `gitlab` |
| `GITLAB_SSH_PORT` | SSH port advertised in clone URLs | `GIT_PORT` |
| `GIT_PORT` | Host SSH port for Git operations | `2222` |
| `GITLAB_SSH_HOST` | SSH hostname shown in clone URLs | `${SERVICE_DOMAIN}` |
| `GITLAB_EMAIL` | Sender email for notifications | `noreply@example.com` |
| `GITLAB_EMAIL_DISPLAY_NAME` | Email display name | `BeeCompose GitLab` |
| `GITLAB_BACKUP_SCHEDULE` | Backup schedule (legacy `GITLAB_BACKUPS` accepted) | `daily` |
| `GITLAB_BACKUP_TIME` | Backup time (HH:MM) | `04:00` |
| `GITLAB_BACKUP_EXPIRY` | Backup retention (seconds) | `172800` |
| `GITLAB_BACKUP_SKIP` | Skip backup components | _(empty)_ |
| `GITLAB_NOTIFY_ON_BROKEN_BUILDS` | Email on broken builds | `true` |
| `GITLAB_PROJECTS_SNIPPETS` | Enable project snippets | `true` |
| `NGINX_MAX_UPLOAD_SIZE` | Max upload size | `100m` |
| `PUMA_PER_WORKER_MAX_MEMORY_MB` | Puma worker memory limit in MB | `1024` |

### SMTP Configuration (Optional)

| Variable | Description | Default |
|----------|-------------|---------|
| `SMTP_ENABLED` | Enable SMTP | `false` |
| `SMTP_HOST` | SMTP server hostname | - |
| `SMTP_PORT` | SMTP server port | `587` |
| `SMTP_USER` | SMTP username | - |
| `SMTP_PASS` | SMTP password | - |
| `SMTP_DOMAIN` | SMTP domain | - |
| `SMTP_STARTTLS` | Upgrade a connection on port 587 | `true` |
| `SMTP_TLS` | Implicit TLS on port 465 | `false` |
| `SMTP_AUTHENTICATION` | Auth method | `login` |

### IMAP Configuration (Optional - Reply by Email)

| Variable | Description | Default |
|----------|-------------|---------|
| `IMAP_ENABLED` | Enable IMAP | `false` |
| `IMAP_HOST` | IMAP server hostname | - |
| `IMAP_PORT` | IMAP server port | - |
| `IMAP_USER` | IMAP username | - |
| `IMAP_PASS` | IMAP password | - |
| `IMAP_SSL` | Enable SSL | - |

## Volumes

| Volume | Purpose |
|--------|---------|
| `postgres_data` | PostgreSQL database files |
| `gitlab_data` | Git repositories, uploads, and artifacts |
| `redis_data` | Redis persistence |

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 2222 | TCP | SSH for Git operations (configurable via `GIT_PORT`) |

## Post-Deployment

1. **Wait for startup**: GitLab takes 3-5 minutes to fully initialize
2. **Access the UI**: Navigate to `https://gitlab.example.com`
3. **Login as root**: Use username `root` and the `GITLAB_ROOT_PASSWORD`
4. **Configure SSH**: Add your SSH key in User Settings → SSH Keys
5. **Clone via SSH**: Use port 2222 (or your configured `GIT_PORT`):
   ```bash
   git clone ssh://git@gitlab.example.com:2222/username/repo.git
   ```
6. **Configure SMTP**: Enable email notifications by setting SMTP variables
7. **Set up runners**: Install GitLab Runner for CI/CD pipelines

## Common Operations

### Using bc CLI

```bash
bc gitlab logs -f     # View logs
bc gitlab restart     # Restart
bc gitlab down        # Stop
bc gitlab update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/gitlab:latest --env-file .env.gitlab"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d

# Access Rails console
docker exec -it gitlab sudo -u git -H bundle exec rails console -e production

# Create backup manually
docker exec -it gitlab sudo -u git -H bundle exec rake gitlab:backup:create RAILS_ENV=production
```

## Troubleshooting

### GitLab takes too long to start
GitLab requires significant startup time (3-5 minutes). Check logs for progress:
```bash
dc logs -f gitlab
```

### SSH clone fails
Ensure the `GIT_PORT` is accessible and not blocked by firewall. Verify SSH is working:
```bash
ssh -T git@gitlab.example.com -p 2222
```

### Email notifications not working
Verify SMTP settings and check logs for email errors. Test with:
```bash
docker exec -it gitlab sudo -u git -H bundle exec rails console -e production
# Then run: Notify.test_email('your@email.com', 'Test', 'Test').deliver_now
```

### Container not healthy
Check logs with `dc logs gitlab` and ensure all required environment variables are set.

## Links

- [Official Documentation](https://docs.gitlab.com/)
- [Docker Hub](https://hub.docker.com/r/sameersbn/gitlab)
- [GitHub](https://github.com/sameersbn/docker-gitlab)
