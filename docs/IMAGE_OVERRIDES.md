# Migrating image overrides

Skip this step if you use the stack defaults. Dependabot can read a complete
image default such as `${POSTGRES_IMAGE:-postgres:17-alpine}`. It skips
`postgres:${POSTGRES_TAG:-17-alpine}` because the tag is a variable.

Before upgrading a pinned stack, check its private env file, shell exports
and deployment automation. Replace each old setting below with the new
assignment, substituting your existing tag for `<tag>`. Leaving only the
old setting silently selects the stack default. Keep the old file for rollback.

For example, a Metabase deployment with `POSTGRES_TAG=15-alpine` should
use `POSTGRES_IMAGE=postgres:15-alpine`. With the old and new stack versions,
compare the output of the following command using the corresponding env file
from each service directory. Resolve unexpected differences before starting
containers, especially for databases.

```sh
docker compose --env-file .env.local --profile '*' config --images | sort -u
```

- MinIO uses PGSTY Silo for the server and its volume setup job. The table
  below preserves a previous BigBear pin. To adopt Silo, follow the
  [upgrade instructions](../services/minio/README.md#upgrading-an-existing-store)
  and remove the override, or set `MINIO_IMAGE=pgsty/silo:<release-tag>`.
- Zabbix needs **both** server and web assignments to preserve a shared pin.
- Monica requires a PHP-FPM tag such as `5.0.0-beta.5-fpm-alpine` for both
  the application and public assets. [Back up uploads](../services/monica/README.md#upgrading-from-apache)
  before replacing an Apache deployment.
- phpMyAdmin now uses LinuxServer. To preserve an existing upstream image pin
  for rollback, use `PMA_IMAGE=phpmyadmin/phpmyadmin:<tag>`. Remove the override
  to adopt the [new default](../services/phpmyadmin/README.md#configuration-notes).
- Sentry's `KAFKA_BROKER_IMAGE` sets the broker. Its existing `KAFKA_IMAGE`
  sets the initialization job. Pin both to the same image when overriding Kafka.
- Existing full-image overrides and `BEECOMPOSE_VERSION` keep their meaning.
  Rolling `latest` tags need a manual pin for reproducible deployments.

| Stack | Old variable | New assignment |
|---|---|---|
| bitwarden | `VAULTWARDEN_VERSION` | `VAULTWARDEN_IMAGE=vaultwarden/server:<tag>` |
| cabot | `CABOT_VERSION` | `CABOT_IMAGE=cabotapp/cabot:<tag>` |
| cabot | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| cabot | `RABBITMQ_TAG` | `RABBITMQ_IMAGE=rabbitmq:<tag>` |
| claude-code | `CLAUDE_CODE_VERSION` | `CLAUDE_CODE_IMAGE=beevelop/claude:<tag>` |
| cloudflared | `CLOUDFLARED_VERSION` | `CLOUDFLARED_IMAGE=cloudflare/cloudflared:<tag>` |
| confluence | `CONFLUENCE_VERSION` | `CONFLUENCE_IMAGE=atlassian/confluence:<tag>` |
| confluence | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| crowd | `CROWD_VERSION` | `CROWD_IMAGE=atlassian/crowd:<tag>` |
| crowd | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| dependency-track | `DEPENDENCY_TRACK_VERSION` | `DEPENDENCY_TRACK_IMAGE=dependencytrack/bundled:<tag>` |
| directus | `DIRECTUS_VERSION` | `DIRECTUS_IMAGE=directus/directus:<tag>` |
| directus | `MYSQL_TAG` | `MYSQL_IMAGE=mysql:<tag>` |
| duckling | `DUCKLING_VERSION` | `DUCKLING_IMAGE=rasa/duckling:<tag>` |
| gitlab | `GITLAB_VERSION` | `GITLAB_IMAGE=sameersbn/gitlab:<tag>` |
| gitlab | `POSTGRES_TAG` | `POSTGRES_IMAGE=kkimurak/sameersbn-postgresql:<tag>` |
| gitlab | `REDIS_VERSION` | `REDIS_IMAGE=redis:<tag>` |
| graylog | `ELASTICSEARCH_VERSION` | `ELASTICSEARCH_IMAGE=docker.elastic.co/elasticsearch/elasticsearch:<tag>` |
| graylog | `GRAYLOG_VERSION` | `GRAYLOG_IMAGE=graylog/graylog:<tag>` |
| graylog | `MONGO_VERSION` | `MONGO_IMAGE=mongo:<tag>` |
| huginn | `HUGINN_VERSION` | `HUGINN_IMAGE=ghcr.io/huginn/huginn:<tag>` |
| huginn | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| jira | `JIRA_VERSION` | `JIRA_IMAGE=atlassian/jira-software:<tag>` |
| jira | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| keycloak | `KEYCLOAK_VERSION` | `KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:<tag>` |
| keycloak | `POSTGRES_VERSION` | `POSTGRES_IMAGE=postgres:<tag>` |
| libredesk | `LIBREDESK_VERSION` | `LIBREDESK_IMAGE=libredesk/libredesk:<tag>` |
| libredesk | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| libredesk | `REDIS_TAG` | `REDIS_IMAGE=redis:<tag>` |
| metabase | `METABASE_VERSION` | `METABASE_IMAGE=metabase/metabase:<tag>` |
| metabase | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| minio | `MINIO_VERSION` | `MINIO_IMAGE=bigbeartechworld/big-bear-minio:<tag>` |
| monica | `MONICA_VERSION` | `MONICA_IMAGE=monica:<tag>` |
| monica | `MYSQL_TAG` | `MYSQL_IMAGE=mysql:<tag>` |
| mysql | `MYSQL_VERSION` | `MYSQL_IMAGE=mysql:<tag>` |
| n8n | `N8N_VERSION` | `N8N_IMAGE=n8nio/n8n:<tag>` |
| n8n | `POSTGRES_VERSION` | `POSTGRES_IMAGE=postgres:<tag>` |
| nexus | `NEXUS_VERSION` | `NEXUS_IMAGE=sonatype/nexus3:<tag>` |
| phpmyadmin | `PMA_VERSION` | `PMA_IMAGE=linuxserver/phpmyadmin:<tag>` |
| redash | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| redash | `REDASH_VERSION` | `REDASH_IMAGE=redash/redash:<tag>` |
| redash | `REDASH_NGINX_VERSION` | `REDASH_NGINX_IMAGE=redash/nginx:<tag>` |
| redash | `REDIS_TAG` | `REDIS_IMAGE=redis:<tag>` |
| registry | `REGISTRY_VERSION` | `REGISTRY_IMAGE=registry:<tag>` |
| rundeck | `RUNDECK_VERSION` | `RUNDECK_IMAGE=jordan/rundeck:<tag>` |
| sentry | `CLICKHOUSE_TAG` | `CLICKHOUSE_IMAGE=clickhouse/clickhouse-server:<tag>` |
| sentry | `KAFKA_TAG` | `KAFKA_BROKER_IMAGE=confluentinc/cp-kafka:<tag>` |
| sentry | `MEMCACHED_TAG` | `MEMCACHED_IMAGE=memcached:<tag>` |
| sentry | `PGBOUNCER_TAG` | `PGBOUNCER_IMAGE=edoburu/pgbouncer:<tag>` |
| sentry | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| sentry | `REDIS_TAG` | `REDIS_IMAGE=redis:<tag>` |
| sentry | `SEAWEEDFS_TAG` | `SEAWEEDFS_IMAGE=chrislusf/seaweedfs:<tag>` |
| sentry | `SMTP_TAG` | `SMTP_IMAGE=registry.gitlab.com/egos-tech/smtp:<tag>` |
| shields | `SHIELDS_TAG` | `SHIELDS_IMAGE=beevelop/shields:<tag>` |
| shields | `VARNISH_TAG` | `VARNISH_IMAGE=beevelop/varnish:<tag>` |
| sonarqube | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| sonarqube | `SONARQUBE_VERSION` | `SONARQUBE_IMAGE=sonarqube:<tag>` |
| statping | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| statping | `STATPING_VERSION` | `STATPING_IMAGE=adamboutcher/statping-ng:<tag>` |
| traceway | `CLICKHOUSE_TAG` | `CLICKHOUSE_IMAGE=clickhouse/clickhouse-server:<tag>` |
| traceway | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| traceway | `TRACEWAY_VERSION` | `TRACEWAY_IMAGE=ghcr.io/tracewayapp/traceway:<tag>` |
| traefik | `TRAEFIK_VERSION` | `TRAEFIK_IMAGE=traefik:<tag>` |
| traefik-tunnel | `TRAEFIK_VERSION` | `TRAEFIK_IMAGE=traefik:<tag>` |
| tus | `TUS_VERSION` | `TUS_IMAGE=tusproject/tusd:<tag>` |
| weblate | `MEMCACHED_TAG` | `MEMCACHED_IMAGE=memcached:<tag>` |
| weblate | `POSTGRES_TAG` | `POSTGRES_IMAGE=postgres:<tag>` |
| weblate | `REDIS_TAG` | `REDIS_IMAGE=redis:<tag>` |
| weblate | `WEBLATE_VERSION` | `WEBLATE_IMAGE=weblate/weblate:<tag>` |
| zabbix | `MARIADB_VERSION` | `MARIADB_IMAGE=mariadb:<tag>` |
| zabbix | `ZABBIX_VERSION` | `ZABBIX_SERVER_IMAGE=zabbix/zabbix-server-mysql:<tag>` |
| zabbix | `ZABBIX_VERSION` | `ZABBIX_WEB_IMAGE=zabbix/zabbix-web-nginx-mysql:<tag>` |
