# Upgrading MySQL for MySQL, Directus and Monica

Fresh installations can use the bundled MySQL 26.10 Innovation image.
**Do not start 26.10 on a MySQL 8.4 volume.** The
[MySQL upgrade paths](https://dev.mysql.com/doc/refman/26.10/en/upgrade-paths.html)
require an intermediate 9.7 LTS upgrade. Until you are ready, set
`MYSQL_IMAGE=mysql:8.4` in the private environment file for each stack.
A pin in the shell takes precedence over that file.

## Before changing versions

1. Keep the old Compose definition, image digests, passwords and application
   secrets. Preserve Monica's `APP_KEY` and Directus's `DIRECTUS_SECRET`.
   Confirm the resolved image, project name and existing data volume with
   `docker compose --env-file .env.local config --images` and
   `docker compose --env-file .env.local config --volumes` from the service
   directory. Use your actual private env file throughout.
2. Quiesce writes and take a consistent database backup, including grants,
   routines, events and triggers. Also back up Directus uploads and extensions
   or the standalone MySQL configuration volume. Rehearse a restore and both
   upgrade steps on a separate host before changing production.
3. Run MySQL Shell's
   [upgrade checker](https://dev.mysql.com/doc/mysql-shell/9.7/en/mysql-shell-utilities-upgrade.html)
   against each source for the intended target. Resolve findings before proceeding.
   Replace accounts using `mysql_native_password` with `caching_sha2_password`
   after validating client compatibility. Remove any `mysql_native_password`
   startup option from custom configuration before moving to 9.7.

## Upgrade one database at a time

All three stacks name the database service `mysql`. Work in the same project
and directory as the running installation. For OCI deployments, include the
same pinned `-f oci://...` and project options on each command.
Keep application containers and external writers stopped during both steps.

```bash
docker compose --env-file .env.local stop -t 120
MYSQL_IMAGE=mysql:9.7 docker compose --env-file .env.local up -d --pull always --wait mysql
docker compose --env-file .env.local logs --tail 100 mysql
docker compose --env-file .env.local exec mysql mysql -u root -p -e 'SELECT VERSION()'
```

Check the server log for upgrade completion, validate the restored data and
test client logins. Stop here on error. To remain on 9.7 LTS, persist
`MYSQL_IMAGE=mysql:9.7` before restarting the application.

To continue, take another backup and repeat the upgrade checks for 26.10.
After a clean shutdown, start the target and verify its version.

```bash
docker compose --env-file .env.local stop -t 120 mysql
MYSQL_IMAGE=mysql:26.10 docker compose --env-file .env.local up -d --pull always --wait mysql
docker compose --env-file .env.local logs --tail 100 mysql
docker compose --env-file .env.local exec mysql mysql -u root -p -e 'SELECT VERSION()'
```

Update or remove stale image overrides before bringing the application back
up. Check the effective images again, then verify the application can log
in and read and write test records. On rollback, restore the matching
pre-upgrade backup into a clean volume with the previous image and secrets.
Never point an older server at an upgraded data directory.
