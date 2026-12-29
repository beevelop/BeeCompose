# Backup and recovery

**Rehearse a restore before upgrading.** Keep the original data volumes,
private env files, keys, application settings, image digests and pinned
Compose artifact together. Use a separate host for recovery tests.
Several stacks use fixed container names and published ports, so changing
only the project name may still affect the original installation.

## Identify the source

Use the deployed definition, project name and private env file throughout.
For OCI, include the original pinned `-f oci://...` and project options.
For example, from a service directory with Bash and `jq` installed, run

```bash
docker compose --env-file .env.local config --format json |
  jq -e '{project: .name, volumes: (.volumes | map_values(.name))}'
```

Compare those physical names with the **actual mounts** of the relevant
container. For example, inspect Vaultwarden's `/data` mount with

```bash
docker inspect bitwarden --format '{{range .Mounts}}{{println .Destination .Name}}{{end}}'
```

A name filter can include unrelated projects. Mounting a guessed volume
with `docker run -v` can silently create an empty source. Stop if anything
is missing or unexpected.

## Capture a consistent backup

Pause writes, scheduled jobs and workers. For a database dump, keep the
database running. For a filesystem archive, cleanly stop every process
writing to the files first. Never tar the data directory of a running
database. Coordinate database, attachment, queue and object store backups.

Run each example in a fresh private directory. The examples create files
with restricted permissions and refuse to overwrite existing files.
A failed command may still leave a partial file. On error, discard that
backup attempt and start again in another directory.

### Application files

This example requires a stopped `bitwarden` container with the verified
`/data` mount. Keep the container until the archive is checked. Copy the
whole directory so SQLite sidecar files and attachments stay together.

```bash
(
  set -eCo pipefail
  umask 077
  test "$(docker inspect bitwarden --format '{{.State.Status}}')" = exited
  docker cp -a bitwarden:/data/. - | gzip > bitwarden-data.tar.gz
  tar -tzf bitwarden-data.tar.gz > /dev/null
)
```

Verify that the archive contains the expected database and files. If you
use Restic, back up these consistent archives and database dumps to a
separate encrypted repository. Keep its credentials outside the backup.

### PostgreSQL

For a single-owner Metabase database, see the
[PostgreSQL backup and restore procedure](POSTGRES_UPGRADE.md#example-for-a-single-owner-database).
It captures globals separately and restores to a new volume. Use your actual
database service, user and database name. These differ across stacks.
Connect directly to PostgreSQL when using a connection pool.

### MySQL

The following Bash example dumps a single InnoDB application database.
Set `container` to `mysql`, `directus-mysql` or `monica-mysql` and replace
`myapp` with the actual database name. Verify free space for the dump on
both the host and the container's temporary filesystem. Run the command
interactively and enter the current root password at the prompt.

```bash
(
  set -eC
  umask 077
  container=mysql
  database=myapp
  work=$(docker exec "$container" mktemp -d /tmp/beecompose.XXXXXXXX)
  [[ $work == /tmp/beecompose.???????? ]]
  trap 'docker exec "$container" rm -f "$work/app.sql" && docker exec "$container" rmdir "$work"' EXIT
  docker exec -it "$container" mysqldump -u root -p \
    --single-transaction --routines --events --triggers --set-gtid-purged=OFF \
    --result-file="$work/app.sql" --databases "$database"
  docker exec "$container" cat "$work/app.sql" > app.sql
  test -s app.sql
)
```

The password prompt stays out of the SQL file. Capture accounts and grants
separately. Avoid schema changes during the dump. For nontransactional
tables, replication or point-in-time recovery, plan the required locking,
binary logs and GTID handling with your DBA. Rehearse the import on an
empty isolated server with the necessary accounts and privileges. Review
the dump before importing. It selects the original database and may replace
tables. See the [MySQL upgrade path](MYSQL_UPGRADE.md) for staged upgrades.

### Other stores

- **MongoDB.** Quiesce writes before a standalone `mongodump`. Restore with
  compatible Database Tools into an empty isolated instance. For replica
  sets, use a coordinated snapshot or an oplog-aware backup.
- **Redis.** Check persistence settings. For RDB snapshots, wait for
  `BGSAVE` to finish successfully and confirm a new save in `INFO persistence`
  before copying. Preserve the full AOF directory when enabled. Redis may
  prefer AOF over RDB at startup.
- **GitLab.** Follow the [stack guidance](../services/gitlab/) for the
  application backup. Save secrets and configuration separately and copy
  backups off the application volume.
- **Sentry.** Follow the [multi-store procedure](../services/sentry/README.md#upgrading-existing-stores).
  An application export alone cannot recover event storage and queues.

## Verify and recover

1. Check command exit codes, archive contents, checksums and file ownership.
   Back up encryption keys separately. Keep encrypted copies off-host with
   retention matched to your recovery objectives.
2. On an isolated host, provision **new, empty** destination volumes. Use
   compatible database and application versions. Keep external delivery,
   jobs and public routing disabled.
3. Restore data and settings, preserving numeric owners, permissions and
   any required filesystem metadata. Keep application writers stopped until
   the stores have passed their own checks.
4. Verify row counts, permissions, attachments, application login and a test
   write. Recreate the test containers and verify persistence. Record the
   recovery time and repeat the exercise after major changes.
5. For a production cutover, pause writes and take a final consistent backup.
   Retain the old stack and volumes for rollback. Reconcile any subsequent
   writes before switching back.
