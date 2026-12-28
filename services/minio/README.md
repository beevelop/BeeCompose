# MinIO

This single-server S3 stack uses [PGSTY Silo](https://github.com/pgsty/silo), a maintained community fork of MinIO. The BeeCompose service, OCI artifact and environment variables keep their MinIO names. Traefik routes HTTPS requests to the S3 API on port 9000. The web console on port 9001 has no public router.

## Upgrading an existing store

The default changes from BigBear MinIO to the [Silo 20261226 release](https://github.com/pgsty/silo/releases/tag/RELEASE.2026-12-26T00-00-00Z). Review the [migration guide](https://silo.pgsty.com/compatibility/migration/) and [upgrade checklist](https://silo.pgsty.com/release/silo/20261216/#before-upgrade) before pulling.

1. Pause writes and mirrors. Save your old Compose revision, image digest, environment and keys. Stop the old server. Take independent backups of both volumes, including `.minio.sys`, IAM and bucket settings. Rehearse the upgrade on copies.
2. Keep the same project name and credentials. **Set `MINIO_ROOT_PASSWORD` explicitly.** The old shared password fallback has been removed. If you relied on it, rotate to a private password on the old stack and update clients before switching. Remove any `MINIO_IMAGE` override to use the new default.
3. Review lifecycle rules and quotas. Objects nested under an object with the same prefix can become visible to expiration rules. If you purge delete markers by version across replicas, [defer this upgrade](https://github.com/pgsty/silo/issues/217). Check encryption key history and persistent notification queues if enabled.
4. Start the new stack. Check permissions, listings, object versions and tags with application credentials. Write and read a test object and check notifications before resuming traffic. For rollback, stop the new stack and restore the old configuration and pre-upgrade backups together. Preserve and reconcile any newer writes separately.

The server continues to run as UID and GID 1000. The one-shot `minio-volumes` service sets ownership on the two volume roots only. Check custom ownership and certificates before migration. The `minio_config` volume now mounts at `/tmp/.minio` with certificates under `certs/`. Keep TLS termination at Traefik for this stack. If you install a server certificate and key under `certs/`, configure both the health probe and the Traefik backend for HTTPS. The server executable is `silo` and the bundled client is `mcli`.

## New installations

Use Docker Compose with OCI artifact support and a [Traefik](../traefik/) deployment. Create a private `.env.minio` file in the directory where you run the commands. Set your own domain. Generate a password only for an empty store.

```bash
(
  set -eC
  umask 077
  password=$(openssl rand -hex 32)
  cat > .env.minio <<EOF
COMPOSE_PROJECT_NAME=minio
SERVICE_DOMAIN=minio.example.com
MINIO_ROOT_USER=admin
MINIO_ROOT_PASSWORD=$password
EOF
)
```

### Using bc CLI

```bash
bc minio up
bc minio ps
```

### Manual deployment

```bash
docker compose -f oci://ghcr.io/beevelop/minio:latest --env-file .env.minio up -d --pull always
docker compose -f oci://ghcr.io/beevelop/minio:latest --env-file .env.minio ps
```

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for MinIO API access | `minio.example.com` |
| `MINIO_ROOT_USER` | MinIO root username | `admin` |
| `MINIO_ROOT_PASSWORD` | MinIO root password (min 8 characters) | Generate with `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `minio` |
| `MINIO_IMAGE` | Full image reference for both services | [Compose default](docker-compose.yml) |

## Volumes

| Volume | Purpose |
|--------|---------|
| `minio_data` | Object storage data |
| `minio_config` | MinIO configuration |

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 9000 | HTTP | S3-compatible API (via Traefik) |
| 9001 | HTTP | Web console (internal) |

**Note**: The S3 API (port 9000) is exposed via Traefik. The web console (port 9001) is not exposed by default. To access the console, add additional Traefik labels or use port forwarding.

## Post-deployment checks

Check the API through Traefik, then use an S3 client with a dedicated application access key. Grant only the bucket permissions the application needs. To check a bucket with an existing [MinIO Client](https://github.com/minio/mc) alias, replace `myminio` and `my-bucket` below.

```bash
curl -fsS https://minio.example.com/minio/health/ready
mc ls myminio/my-bucket
```

## Common Operations

### Using bc CLI

```bash
bc minio logs -f     # View logs
bc minio restart     # Restart
bc minio down        # Stop
bc minio update      # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/minio:latest --env-file .env.minio"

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

### MinIO not starting
Ensure `MINIO_ROOT_PASSWORD` is at least 8 characters long. Check logs with `docker logs minio`.

### Cannot access via S3 clients
Verify your client is configured with the correct endpoint URL, access key, and secret key. Ensure SSL/TLS is enabled if using HTTPS.

### Permission denied errors
Check that the `MINIO_ROOT_USER` and `MINIO_ROOT_PASSWORD` match your client configuration.

### Container not healthy
Check logs with `dc logs minio` and ensure all required environment variables are set.

## Links

- [Silo documentation](https://silo.pgsty.com/docs/)
- [Container releases](https://hub.docker.com/r/pgsty/silo/tags)
- [S3 and storage compatibility](https://silo.pgsty.com/compatibility/server/)
