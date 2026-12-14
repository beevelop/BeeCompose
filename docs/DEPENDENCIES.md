# Stack dependencies

Each row describes a separate Compose project. Names in the second column
are Compose service names, including optional profiles. Identical names in
different projects do not imply shared databases. The proxy column indicates
membership in the shared `traefik_default` network.

| Stack | Components | Shared proxy network |
|---|---|---|
| [bitwarden](../services/bitwarden/README.md) | bitwarden | yes |
| [cabot](../services/cabot/README.md) | beat, postgres, rabbitmq, web, worker | yes |
| [claude-code](../services/claude-code/README.md) | claude-code | no |
| [cloudflared](../services/cloudflared/README.md) | cloudflared | yes |
| [confluence](../services/confluence/README.md) | confluence, postgresql | yes |
| [crowd](../services/crowd/README.md) | crowd, postgresql | yes |
| [dependency-track](../services/dependency-track/README.md) | dtrack | yes |
| [directus](../services/directus/README.md) | directus, mysql | yes |
| [duckling](../services/duckling/README.md) | duckling | yes |
| [gitlab](../services/gitlab/README.md) | database, gitlab, redis | yes |
| [graylog](../services/graylog/README.md) | elasticsearch, graylog, mongodb | yes |
| [huginn](../services/huginn/README.md) | huginn, postgres | yes |
| [jira](../services/jira/README.md) | jira, postgresql | yes |
| [keycloak](../services/keycloak/README.md) | keycloak, postgres | yes |
| [libredesk](../services/libredesk/README.md) | db, libredesk, redis | yes |
| [metabase](../services/metabase/README.md) | database, metabase | yes |
| [minio](../services/minio/README.md) | minio | yes |
| [monica](../services/monica/README.md) | monica, mysql | yes |
| [mysql](../services/mysql/README.md) | mysql | no |
| [n8n](../services/n8n/README.md) | n8n, postgres | yes |
| [nexus](../services/nexus/README.md) | nexus | yes |
| [openvpn](../services/openvpn/README.md) | openvpn, openvpn-add-client, openvpn-init, openvpn-tcp, openvpn-tcp-init | no |
| [phpmyadmin](../services/phpmyadmin/README.md) | phpmyadmin | yes |
| [redash](../services/redash/README.md) | nginx, postgres, redis, server, worker | yes |
| [registry](../services/registry/README.md) | registry | yes |
| [rundeck](../services/rundeck/README.md) | rundeck | yes |
| [sentry](../services/sentry/README.md) | web, relay, postgres, pgbouncer, kafka, redis, clickhouse, snuba-api, symbolicator, workers and optional consumers | yes |
| [shields](../services/shields/README.md) | shields, varnish | yes |
| [sonarqube](../services/sonarqube/README.md) | database, sonarqube | yes |
| [statping](../services/statping/README.md) | postgres_statping, statping | yes |
| [traefik](../services/traefik/README.md) | traefik, traefik-init | yes |
| [traefik-tunnel](../services/traefik-tunnel/README.md) | traefik, traefik-init | yes |
| [tus](../services/tus/README.md) | tus | yes |
| [weblate](../services/weblate/README.md) | cache, postgres, redis, weblate | yes |
| [zabbix](../services/zabbix/README.md) | database, server, web | yes |

## Inspect a stack

```bash
cd services/sentry
docker compose --env-file .env.example --profile '*' config --services
docker compose --env-file .env.example --profile '*' config --format json |
  jq '.services | map_values(.depends_on // {})'
```

Choose one Traefik mode. Both create the same network and share a project
name. Start the proxy before applications that join its external network.
Tunnel mode also needs a configured cloudflared connector. Private database
networks remain separate. A standalone phpMyAdmin needs a reachable database
address, since it does not join the standalone MySQL network automatically.

A healthy dependency can gate startup. A started dependency only guarantees
start order. Initialization, schema migrations and user creation can still
require operator action. Follow each linked README before first use.
