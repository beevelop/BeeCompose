# LibreDesk

[LibreDesk](https://github.com/abhinavxd/libredesk) provides a shared support inbox.
Traefik routes HTTPS to port 9000. PostgreSQL and Redis are only on the private
service network. No host ports or local configuration mounts are needed.

## Upgrade notes

Follow the [PostgreSQL major upgrade guide](../../docs/POSTGRES_UPGRADE.md)
before switching an existing database to PostgreSQL 19.
Drain queued work before Redis 8. Snapshot the stopped `redis_data`
volume including the complete append-only directory and manifest. Leave
append-only persistence and per-write sync enabled. After startup verify a
test message is processed. Use the pre-upgrade snapshot if reverting Redis.

## Configure

Start [Traefik](../traefik/README.md) or [Traefik Tunnel](../traefik-tunnel/README.md)
and point your hostname at it. Both use the external `traefik_default` network.
From the BeeCompose checkout, create a private environment file.

```sh
cd services/libredesk
umask 077
cp .env.example .env.libredesk
```

Edit `.env.libredesk` before starting. Replace all example credentials.

| Variable | Value |
| --- | --- |
| `SERVICE_DOMAIN` | DNS hostname without scheme or path, e.g. `libredesk.example.com` |
| `DB_PASS` | Unique PostgreSQL password. Use `openssl rand -hex 24` to avoid connection string delimiters. |
| `LIBREDESK_ENCRYPTION_KEY` | Exactly 32 bytes. Generate with `openssl rand -hex 16` once and keep a secure backup. |
| `LIBREDESK_SYSTEM_USER_PASSWORD` | Initial password for `System`. Use 10–72 ASCII characters including uppercase, lowercase, a digit and a symbol. |

## Start

Use one of these methods from the directory containing `.env.libredesk`.

With the [bc CLI](../../README.md) after publication to GHCR:

```sh
bc libredesk up
bc libredesk ps
bc libredesk logs -f
```

With Docker Compose and the published OCI artifact:

```sh
docker compose -f oci://ghcr.io/beevelop/libredesk:latest --env-file .env.libredesk up -d --wait
```

From this checkout, including before the first release:

```sh
docker compose --env-file .env.libredesk up -d --wait
docker compose --env-file .env.libredesk ps
```

## First login

1. Check `https://libredesk.example.com/health` using your hostname. A healthy server returns HTTP 200 and `"data":true`.
2. Open the HTTPS site and sign in as `System` with the initial password. Secure cookies require HTTPS.
3. In **Admin → General** (`/admin/general`), set the root URL to your full HTTPS URL and update the default localhost favicon URL. LibreDesk stores these settings in PostgreSQL. Changing the Traefik hostname alone leaves generated links unchanged.
4. Configure your inbox and outgoing mail with your provider's credentials. Send a test message and reply to verify delivery.

Remove the initial password from the environment file after setup and recreate the app.
Changing that variable does not reset an existing account. To reset it interactively, run
`docker exec -it libredesk ./libredesk --set-system-user-password`.

## Maintenance

Startup waits for PostgreSQL and Redis, installs the schema only on a fresh
database, then runs pending upgrades before serving requests. Redis syncs its append-only
file on every write to protect queued messages. Back up PostgreSQL,
the `uploads` and `redis_data` volumes, and the original encryption key before
upgrading. Restore the same key to keep encrypted credentials readable.
Use `bc libredesk update` for OCI updates or pull and rerun the Compose startup
command for your deployment. Keep the project name stable to reuse the volumes.
