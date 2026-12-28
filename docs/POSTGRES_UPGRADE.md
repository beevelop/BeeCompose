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

Use the **deployed definition** for the backup. In a checkout, use the
service directory and set `source_file=./docker-compose.yml`. If you deployed
via `bc` or OCI, set `source_file` to the exact pinned artifact, for example
`oci://ghcr.io/beevelop/metabase:v26.1.6` only if that is your deployed
release. Avoid a floating tag. Use the same Compose project name as before.
Run the backup in a private directory with no existing dump files.

```sh
old_stack() { docker compose --env-file .env.metabase -f "${source_file:?set source_file}" "$@"; }
umask 077
old_stack exec -T database sh -ec \
  'pg_dump -Fc -U "$POSTGRES_USER" "$POSTGRES_DB"' > metabase.dump &&
old_stack exec -T database sh -ec \
  'pg_dumpall --globals-only -U "$POSTGRES_USER"' > globals.sql
```

**Stop if either command fails.** Rehearse the restore on an isolated host.
After a successful rehearsal and final backup, stop the old stack without
removing volumes. Keep the old image, Compose definition and stopped volume intact.

Set `target_file` to the new, pinned OCI reference or a path to the matching
`services/metabase/docker-compose.yml` in the target release checkout.
Set `POSTGRES_IMAGE` in a separate `.env.target` copy of your env file. Keep
the original user, password, application database name and project name.
Create `migration.yml` with a **new, unused** volume name unique to this
deployment. On first startup, initialize only the maintenance database
`postgres` so that `pg_restore --create` can create the original application
database with its settings and access privileges. This example requires
an application database named `metabase`, distinct from `postgres`.

```yaml
services:
  database:
    environment:
      POSTGRES_DB: postgres
volumes:
  postgres_data:
    name: metabase_pg19_restore
```

```sh
new_stack() {
  docker compose --env-file .env.target -f "${target_file:?set target_file}" -f migration.yml "$@"
}
new_stack config
```

Inspect the resolved image and destination volume privately. Configuration
output includes credentials. Run `new_stack up -d --wait database` only after
confirming both. Review `globals.sql`. Recreate missing roles and tablespaces
and apply relevant grants and `ALTER ROLE` settings, including those for the
existing owner initialized by Compose. Preserve the configured login. Avoid
blindly replaying password changes or duplicate role creation.

```sh
new_stack exec -T database sh -ec \
  'pg_restore --exit-on-error --create -U "$POSTGRES_USER" -d postgres' < metabase.dump &&
new_stack exec -T database sh -ec 'vacuumdb --analyze-in-stages -U "$POSTGRES_USER" metabase'
```

**Do not cut over if either step fails.** A partial restore can leave objects
behind. Stop the destination stack, select another unused destination volume
in `migration.yml` and repeat initialization and restore after fixing the error.
Verify database settings, row counts, owners and grants. Remove just the
`services` section from `migration.yml` to restore the normal database env
setting. Retain the new volume mapping in every future invocation. The example
uses manual Compose because a plain `bc` command would omit the override.
Start the rest of the stack with `new_stack up -d`, check application migrations
and validate reads and writes before reopening traffic. To roll back, stop
the new stack and return to the old Compose definition, images, secrets and
matching data snapshots. Reconcile any writes made after cutover before
switching back.
