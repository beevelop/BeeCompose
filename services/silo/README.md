# Silo

This single-server S3 stack runs [PGSTY Silo](https://github.com/pgsty/silo), a maintained fork of MinIO. Traefik routes HTTPS to the API on port 9000. The web console on port 9001 has no public router.

## Upgrading an existing store

**The stack name changed from `minio` to `silo`.** New deployments create `silo_data` and `silo_config`. If you start with the new defaults, your existing buckets will appear to be missing. Reconnect both original volumes before starting the new service.

| Setting | Previous | Current |
|---|---|---|
| Compose artifact | `ghcr.io/beevelop/minio` | `ghcr.io/beevelop/silo` |
| CLI and environment file | `bc minio`, `.env.minio` | `bc silo`, `.env.silo` |
| Project, server and Traefik router | `minio` | `silo` |
| Setup job | `minio-volumes` | `silo-volumes` |
| Root credentials | `MINIO_ROOT_USER`, `MINIO_ROOT_PASSWORD` | `SILO_ROOT_USER`, `SILO_ROOT_PASSWORD` |
| Image override | `MINIO_IMAGE` | `SILO_IMAGE` |

1. Pause writes, mirrors and scheduled updates. Record the current image digest, Compose version and volume names. Inspect the old container before removing it.

   ```bash
   docker inspect minio --format '{{range .Mounts}}{{println .Destination .Name}}{{end}}'
   ```

2. Stop the old project with its original Compose file or OCI reference. Keep the volumes. Never run both servers on the same store. Save independent backups of both volumes, including `.minio.sys`, IAM, bucket settings and certificates. Keep the old environment file and keys for rollback.

   ```bash
   # For an existing installation on the old latest artifact
   docker compose -f oci://ghcr.io/beevelop/minio:latest --env-file .env.minio down
   ```

3. Create a private `.env.silo` using the table above. Preserve your domain and actual credential values. Set `SILO_ROOT_PASSWORD` explicitly. Omit the old image override unless you need to keep a specific `pgsty/silo` release. Add these settings, replacing the example names with the **actual** volumes from step 1. Keep them on subsequent deployments.

   ```dotenv
   COMPOSE_PROJECT_NAME=silo
   SILO_EXTERNAL_VOLUMES=true
   SILO_DATA_VOLUME=minio_data
   SILO_CONFIG_VOLUME=minio_config
   ```

4. Verify the selected volume names with `jq` before starting. External mode makes Compose fail if a named volume is missing. Update any automation, Traefik references and internal clients using the old name. The old OCI artifact no longer receives updates. If your CLI pins a release from before the rename, use `bc -v latest silo up` until you select a release containing Silo.

   ```bash
   docker compose -f oci://ghcr.io/beevelop/silo:latest --env-file .env.silo config --format json |
     jq -e '.volumes | select(.silo_data.external and .silo_config.external) | map_values(.name)'
   ```

   If the names match the original store, start Silo.

   ```bash
   docker compose -f oci://ghcr.io/beevelop/silo:latest --env-file .env.silo up -d --wait
   ```

5. Use application credentials to verify listings, historical versions, tags and permissions. Write and read a test object and check notifications before resuming traffic. For rollback, stop Silo and restore the old configuration and pre-upgrade backups together. Preserve and reconcile any newer writes separately.

If you still run BigBear MinIO, review the [Silo migration guide](https://silo.pgsty.com/compatibility/migration/) and [upgrade checklist](https://silo.pgsty.com/release/silo/20261216/#before-upgrade) before switching. Rehearse on copies. Review lifecycle rules, quota headroom, encryption key history and persistent notification queues. If you purge delete markers by exact version across replicas, [defer this upgrade](https://github.com/pgsty/silo/issues/217).

## New installations

Use Docker Compose with OCI artifact support and a [Traefik](../traefik/) deployment. Create a private `.env.silo` file in the directory where you run the commands. Set your own domain. Generate a password only for an empty store.

```bash
(
  set -eC
  umask 077
  password=$(openssl rand -hex 32)
  cat > .env.silo <<EOF
COMPOSE_PROJECT_NAME=silo
SERVICE_DOMAIN=silo.example.com
SILO_ROOT_USER=admin
SILO_ROOT_PASSWORD=$password
EOF
)
```

### Using bc CLI

```bash
bc silo up
bc silo ps
```

### Manual deployment

```bash
docker compose -f oci://ghcr.io/beevelop/silo:latest --env-file .env.silo up -d --pull always
docker compose -f oci://ghcr.io/beevelop/silo:latest --env-file .env.silo ps
```

## Settings

| Variable | Purpose | Default |
|---|---|---|
| `SERVICE_DOMAIN` | Domain for the S3 API | Set your own domain |
| `SILO_ROOT_USER` | Root username | `admin` |
| `SILO_ROOT_PASSWORD` | Root password of at least eight characters | Required |
| `COMPOSE_PROJECT_NAME` | Compose project | `silo` |
| `SILO_IMAGE` | Full image reference for both services | [Compose default](docker-compose.yml) |
| `SILO_DATA_VOLUME` | Docker volume for the object store | `<project>_data` |
| `SILO_CONFIG_VOLUME` | Docker volume for configuration and certificates | `<project>_config` |
| `SILO_EXTERNAL_VOLUMES` | Require two existing Docker volumes | `false` |

The server runs as UID and GID 1000. The network-isolated `silo-volumes` job sets ownership of the two volume roots only. The data volume mounts at `/data` and the configuration volume at `/tmp/.silo`. If you install a server certificate and key under `certs/`, configure both the health probe and the Traefik backend for HTTPS.

Silo retains the upstream `MINIO_*` environment names and `/minio/health/ready` API path. Compose maps your `SILO_*` credentials to the server's environment. Keep the BeeCompose names in your deployment file.

## Verification and operations

Check the API through Traefik. For application access, use an S3 client with a dedicated key restricted to the required buckets.

```bash
curl -fsS https://silo.example.com/minio/health/ready
bc silo ps
```

Use `bc silo logs -f` for logs, `bc silo restart` to restart, `bc silo update` to pull and recreate, or `bc silo down` to stop and remove the containers.

For manual operation, use the same Compose command as above with `logs -f`, `restart`, `pull` followed by `up -d`, or `down`. If startup fails, check `docker logs silo`, the volume names and the password. The setup job should exit successfully. The image includes the `silo` server and the `mcli` client.

## Links

- [Silo documentation](https://silo.pgsty.com/docs/)
- [Container releases](https://hub.docker.com/r/pgsty/silo/tags)
- [S3 and storage compatibility](https://silo.pgsty.com/compatibility/server/)
