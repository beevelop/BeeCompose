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
   Use the deployed Compose definition, project and private env file for the backup.
   Compare the physical names below with the running container. The logical
   volume keys from `config --volumes` alone cannot identify the data store.
   In the service directory, with `jq` installed, run

   ```bash
   docker compose --env-file .env.local config --format json |
     jq -e '{project: .name, image: .services.mysql.image, volumes: (.volumes | map_values(.name))}'
   docker inspect --format '{{range .Mounts}}{{println .Destination .Name}}{{end}}' \
     "$(docker compose --env-file .env.local ps -q mysql)"
   ```

   Stop if the volume at `/var/lib/mysql` differs or you cannot confirm
   the source. When using OCI, include the original pinned `-f oci://...`
   and project options on both Compose commands.
2. Quiesce writes and take a [consistent database backup](BACKUP.md#mysql).
   Include grants, routines, events and triggers. Also save Directus uploads and
   extensions, [Monica uploads](../services/monica/README.md#upgrading-from-apache)
   or the standalone MySQL configuration volume as applicable. Rehearse the
   restore and both upgrades on a separate host before changing production.
3. Run MySQL Shell's
   [upgrade checker](https://dev.mysql.com/doc/mysql-shell/9.7/en/mysql-shell-utilities-upgrade.html)
   against each source for the intended target. Resolve findings before proceeding.
   Replace accounts using `mysql_native_password` with `caching_sha2_password`
   after validating client compatibility. Remove any `mysql_native_password`
   startup option from custom configuration before moving to 9.7.

## Upgrade one database at a time

All three stacks name the database service `mysql`. Work in the same project
and directory as the running installation. For OCI deployments, use the
pinned target artifact with the original project options.
Keep application containers and external writers stopped during both steps.
The commands below require a **target** Compose definition that honors
`MYSQL_IMAGE`. Older definitions using `MYSQL_TAG` or `MYSQL_VERSION` ignore
that setting. Check `MYSQL_IMAGE=mysql:9.7 docker compose --env-file .env.local config --images`
and verify the destination volume again before proceeding. Repeat for 26.10.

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
