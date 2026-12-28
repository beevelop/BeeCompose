# Upgrading PostgreSQL in an existing stack

This guide covers stacks that mount `postgres_data` at
`/var/lib/postgresql/data` using the official PostgreSQL image. From PostgreSQL
18 the image defaults to a [version-specific data directory](https://github.com/docker-library/postgres/pull/1259).
BeeCompose sets `PGDATA` explicitly to keep using the same named volume.
PostgreSQL will refuse an incompatible data directory. **Changing the image
does not upgrade the database.** New installations can start normally.

## Before updating

1. Check the application vendor's supported database versions and installed
   extensions. Pin `POSTGRES_IMAGE` to the current image in the private
   deployment env file until ready to migrate. Use the existing Compose
   project name and check the actual volume with `docker inspect`.
2. Stop writes, including workers and scheduled jobs. Leave the old database
   running for a logical backup. Save application secrets, file storage and
   any queues together with the database backup.
3. Dump every application database with a compatible `pg_dump`. Keep role
   and tablespace definitions from `pg_dumpall --globals-only` protected
   like credentials. For large deployments, consider [pg_upgrade](https://www.postgresql.org/docs/current/pgupgrade.html)
   instead. Review [upstream upgrade instructions](https://www.postgresql.org/docs/current/upgrading.html)
   and the release notes for each intervening major version.

## Example for a single-owner database

The commands use Metabase's service name and assume a single database
owned by the configured user. Adapt the service, database, project and env
file to the running deployment. Include any extra roles, grants, extensions
and databases in a customized backup and restore plan.

```sh
umask 077
docker compose --env-file .env.local exec -T database sh -ec \
  'pg_dump -Fc -U "$POSTGRES_USER" "$POSTGRES_DB"' > metabase.dump
docker compose --env-file .env.local exec -T database sh -ec \
  'pg_dumpall --globals-only -U "$POSTGRES_USER"' > globals.sql
```

Rehearse the restore on an isolated host. Stop the old stack without removing
volumes. Keep the old image, Compose definition and stopped volume intact.
Use a fresh destination volume for the new major version. For example, add
a second Compose file named `migration.yml` and choose a **new, unused**
volume name unique to this deployment.

```yaml
volumes:
  postgres_data:
    name: metabase_pg19_restore
```

Set `POSTGRES_IMAGE` to the target version. Check the resolved volume and
image with `docker compose config` using both files. Start only the database
and restore into the empty database created by the image. Review the saved
globals and recreate any missing roles before restoring. The example uses
the original user and password supplied by Compose.

```sh
dc() { docker compose --env-file .env.local -f docker-compose.yml -f migration.yml "$@"; }
dc up -d --wait database
dc exec -T database sh -ec \
  'pg_restore --exit-on-error -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < metabase.dump
dc exec -T database sh -ec 'vacuumdb --analyze-in-stages -U "$POSTGRES_USER" "$POSTGRES_DB"'
```

Verify database size, row counts, owners and grants. Keep the new volume
mapping in every future invocation. The example uses manual Compose because
a plain `bc` command would omit the override. Start the rest of the stack
with `dc up -d`, check application migrations and validate reads and writes
before reopening traffic. To roll back, stop the new stack and return to the
old Compose definition, images, secrets and matching data snapshots. Reconcile
any writes made after cutover before switching back.
