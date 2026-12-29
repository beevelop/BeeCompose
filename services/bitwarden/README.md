# Bitwarden (Vaultwarden)

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Self-hosted password manager using Vaultwarden, a lightweight Bitwarden-compatible server written in Rust.

## Upgrading to Vaultwarden 1.38

[Version 1.38](https://github.com/dani-garcia/vaultwarden/releases/tag/1.38.0)
is required for clients 2026.12.0 and newer. Update clients to at least
2026.10.1 before creating or upgrading accounts with V2 encryption.
Back up the complete data volume before upgrading. Keep the public
`DOMAIN` stable when using passkeys.

Review organizations with account recovery enabled. The single-organization
requirement now defaults to true. To retain the previous behavior temporarily,
set `ENFORCE_SINGLE_ORG_WITH_RESET_PW_POLICY=false` in the private env file.
Check any settings saved through the admin panel as they can override the
environment. The example disables admin access until you supply a unique token.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Quick Start

**New installations only.** Keep existing data, the public domain and
private settings on upgrades. If you do not use mail, remove unused
`SMTP_*` entries, including blank values. Vaultwarden treats an empty
`SMTP_HOST` as a configured mail server and can refuse to start.

Restrict access to your IP or private network during setup. In a private
deployment directory, use Bash and OpenSSL to create `.env.bitwarden`.
This generates a temporary admin token so you can invite the first user
with public registration closed and mail disabled. The command refuses
to overwrite an existing file.

```bash
(
  set +x
  set -eC
  umask 077
  admin_token=$(openssl rand -hex 32)
  cat > .env.bitwarden <<EOF
COMPOSE_PROJECT_NAME=bitwarden
SERVICE_DOMAIN=bitwarden.example.com
SIGNUPS_ALLOWED=false
ADMIN_TOKEN=$admin_token
EOF
)
```

Set `SERVICE_DOMAIN` to your public hostname. Choose one deployment method.
The subshell clears exported mail, admin token and signup settings so
Compose reads these values from your file. Use the same precautions on
subsequent deployments.

### Using bc CLI

[Install the CLI](../../README.md#bc-cli-installation) if needed.

```bash
(
  unset ADMIN_TOKEN SIGNUPS_ALLOWED SMTP_HOST SMTP_FROM SMTP_PORT SMTP_SECURITY SMTP_USERNAME SMTP_PASSWORD
  bc bitwarden up
  bc bitwarden ps
)
```

### Manual Deployment

```bash
(
  unset ADMIN_TOKEN SIGNUPS_ALLOWED SMTP_HOST SMTP_FROM SMTP_PORT SMTP_SECURITY SMTP_USERNAME SMTP_PASSWORD
  docker compose -f oci://ghcr.io/beevelop/bitwarden:latest --env-file .env.bitwarden up -d --pull always
  docker compose -f oci://ghcr.io/beevelop/bitwarden:latest --env-file .env.bitwarden ps
)
```

### Create the first account

1. Open `https://bitwarden.example.com/admin` on your domain. Use the
   temporary token in `.env.bitwarden` to invite your own email address.
   Avoid saving settings in the panel during setup. Doing so can persist
   the temporary token in `/data/config.json`.
2. With SMTP disabled, no invitation email is sent. Immediately register
   at `https://bitwarden.example.com/#/signup` on your domain using the
   exact address you invited. Keep access restricted until you have
   claimed the account.
3. Remove `ADMIN_TOKEN` from `.env.bitwarden` and repeat the same deployment
   block. Verify that `/admin` returns HTTP 404 and public registration
   remains closed before allowing other traffic. Back up the data volume
   and private settings securely. The registration link can still appear
   so invited users can create their accounts.

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| bitwarden | vaultwarden/server | Password vault server |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Bitwarden access | `bitwarden.example.com` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `bitwarden` |
| `ADMIN_TOKEN` | Admin panel access token (leave empty to disable) | _(empty)_ |
| `SMTP_HOST` | SMTP server hostname | Unset |
| `SMTP_FROM` | Email sender address | Unset |
| `SMTP_PORT` | SMTP server port | `587` |
| `SMTP_SECURITY` | SMTP security (`starttls`, `force_tls`, `off`) | `starttls` |
| `SMTP_USERNAME` | SMTP authentication username | Unset |
| `SMTP_PASSWORD` | SMTP authentication password | Unset |

### Registration and password hints

| Setting | Value | Description |
|---------|-------|-------------|
| `SIGNUPS_ALLOWED` | `false` | Set to true only when intentionally accepting public registrations |
| `ENFORCE_SINGLE_ORG_WITH_RESET_PW_POLICY` | `true` | Require single-organization membership with the password reset policy |
| `SHOW_PASSWORD_HINT` | `false` | Password hints hidden |

## Volumes

| Volume | Purpose |
|--------|---------|
| `bitwarden_data` | Vault data, attachments, and SQLite database |

## Post-Deployment

### Email delivery

For email verification and email-based two-factor authentication, set
`SMTP_HOST` and `SMTP_FROM` together in `.env.bitwarden`. Match the port
and security mode to your provider. For authenticated SMTP, set both
`SMTP_USERNAME` and `SMTP_PASSWORD`. Omit both keys for a trusted relay
without authentication. Reapply the deployment block and test delivery.

### Ongoing admin access

If you need to keep the panel enabled, follow Vaultwarden's
[admin token hardening instructions](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page#secure-the-admin_token).
Single-quote the Argon2 hash in `.env.bitwarden` to preserve its dollar
signs. Keep the original token in your password manager.

## Common Operations

### Using bc CLI

```bash
bc bitwarden logs -f     # View logs
bc bitwarden restart     # Restart
bc bitwarden down        # Stop
bc bitwarden update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/bitwarden:latest --env-file .env.bitwarden"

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

### Admin panel not accessible
Ensure `ADMIN_TOKEN` is set. An empty token disables the admin panel entirely.

### Admin panel still enabled
If you saved settings in the panel, follow Vaultwarden’s
[steps to disable admin access](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page#disabling-the-admin-page).
A saved `admin_token` in `/data/config.json` overrides the environment.

### Emails not sending
Verify SMTP settings. Test with `SMTP_SECURITY=starttls` first, then try `force_tls` for port 465.

### Container not healthy
Check logs with `dc logs bitwarden` and ensure the domain is correctly configured.

## Links

- [Vaultwarden Documentation](https://github.com/dani-garcia/vaultwarden/wiki)
- [Vaultwarden on Docker Hub](https://hub.docker.com/r/vaultwarden/server)
- [Vaultwarden GitHub](https://github.com/dani-garcia/vaultwarden)
- [Bitwarden Help Center](https://bitwarden.com/help/)
