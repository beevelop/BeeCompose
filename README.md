# BeeCompose

**Production-ready Docker Compose stacks, published as OCI artifacts.**

Deploy any stack in the [service catalog](#select-a-service-to-deploy) directly from GitHub Container Registry. Each package contains the Compose definition for one service and its dependencies.

> **Note:** This README appears on all package pages because GitHub Container Registry
> doesn't support per-package READMEs. For detailed documentation, see the service-specific
> README linked in the table below.

## Select a Service to Deploy

Click on a service name to view its detailed README with configuration options, environment variables, and deployment instructions.

| Service | Description | OCI Artifact |
|---------|-------------|--------------|
| [bitwarden](services/bitwarden/README.md) | Self-hosted password manager (Vaultwarden) | `ghcr.io/beevelop/bitwarden` |
| [cabot](services/cabot/README.md) | Monitoring and alerting platform | `ghcr.io/beevelop/cabot` |
| [claude-code](services/claude-code/README.md) | Remote Claude Code instance with remote control | `ghcr.io/beevelop/claude-code` |
| [cloudflared](services/cloudflared/README.md) | Cloudflare Tunnel for zero-trust access | `ghcr.io/beevelop/cloudflared` |
| [confluence](services/confluence/README.md) | Atlassian team collaboration and wiki | `ghcr.io/beevelop/confluence` |
| [crowd](services/crowd/README.md) | Atlassian SSO and identity management | `ghcr.io/beevelop/crowd` |
| [dependency-track](services/dependency-track/README.md) | OWASP component analysis platform | `ghcr.io/beevelop/dependency-track` |
| [directus](services/directus/README.md) | Headless CMS and REST/GraphQL API | `ghcr.io/beevelop/directus` |
| [duckling](services/duckling/README.md) | NLP text parser for structured data | `ghcr.io/beevelop/duckling` |
| [gitlab](services/gitlab/README.md) | Complete DevOps platform with CI/CD | `ghcr.io/beevelop/gitlab` |
| [graylog](services/graylog/README.md) | Centralized log management | `ghcr.io/beevelop/graylog` |
| [huginn](services/huginn/README.md) | Self-hosted IFTTT/Zapier alternative | `ghcr.io/beevelop/huginn` |
| [jira](services/jira/README.md) | Atlassian issue tracking and projects | `ghcr.io/beevelop/jira` |
| [keycloak](services/keycloak/README.md) | Identity and access management | `ghcr.io/beevelop/keycloak` |
| [libredesk](services/libredesk/README.md) | Customer support and shared inbox | `ghcr.io/beevelop/libredesk` |
| [metabase](services/metabase/README.md) | Business intelligence and analytics | `ghcr.io/beevelop/metabase` |
| [monica](services/monica/README.md) | Personal relationship management | `ghcr.io/beevelop/monica` |
| [mysql](services/mysql/README.md) | MySQL database server | `ghcr.io/beevelop/mysql` |
| [n8n](services/n8n/README.md) | Workflow automation platform | `ghcr.io/beevelop/n8n` |
| [nexus](services/nexus/README.md) | Sonatype artifact repository manager | `ghcr.io/beevelop/nexus` |
| [phpmyadmin](services/phpmyadmin/README.md) | MySQL web administration | `ghcr.io/beevelop/phpmyadmin` |
| [redash](services/redash/README.md) | Data visualization and dashboards | `ghcr.io/beevelop/redash` |
| [registry](services/registry/README.md) | Private Docker registry | `ghcr.io/beevelop/registry` |
| [rundeck](services/rundeck/README.md) | Job scheduler and runbook automation | `ghcr.io/beevelop/rundeck` |
| [sentry](services/sentry/README.md) | Error tracking and performance monitoring | `ghcr.io/beevelop/sentry` |
| [shields](services/shields/README.md) | Self-hosted badge generation | `ghcr.io/beevelop/shields` |
| [silo](services/silo/README.md) | S3-compatible object storage | `ghcr.io/beevelop/silo` |
| [sonarqube](services/sonarqube/README.md) | Code quality inspection | `ghcr.io/beevelop/sonarqube` |
| [statping](services/statping/README.md) | Status page and uptime monitoring | `ghcr.io/beevelop/statping` |
| [traceway](services/traceway/README.md) | OpenTelemetry traces, metrics, logs and error tracking | `ghcr.io/beevelop/traceway` |
| [traefik](services/traefik/README.md) | Reverse proxy with automatic HTTPS | `ghcr.io/beevelop/traefik` |
| [traefik-tunnel](services/traefik-tunnel/README.md) | Traefik for Cloudflare Tunnel (no exposed ports) | `ghcr.io/beevelop/traefik-tunnel` |
| [tus](services/tus/README.md) | Resumable file upload server | `ghcr.io/beevelop/tus` |
| [weblate](services/weblate/README.md) | Continuous localization platform | `ghcr.io/beevelop/weblate` |
| [zabbix](services/zabbix/README.md) | Enterprise monitoring solution | `ghcr.io/beevelop/zabbix` |

## Before deployment

Review image scan results and upstream support status before exposing any service.

1. Choose [public Traefik](services/traefik/README.md) or
   [tunnel mode](services/traefik-tunnel/README.md) for routed services.
   Both use `traefik_default`. Set up the proxy before starting a routed stack.
2. Follow the service's setup guide to create a private file such as `.env.metabase`.
   The values in `.env.example` and the built-in development defaults are public.
   Replace all example credentials and keys before exposing the service.
3. Review the service README for initialization and migration steps. Back up
   keys and volumes before upgrading. An OCI tag pins the Compose definition.
   Rolling image tags can still change when pulled.

### Upgrade notes

- **Image overrides have changed.** Before upgrading, [migrate tag-only
  overrides](docs/IMAGE_OVERRIDES.md) in deployment files and shell variables.
  For example, replace `POSTGRES_TAG=17-alpine` with
  `POSTGRES_IMAGE=postgres:17-alpine`. Old keys are ignored, which can
  silently change the version of a database.
- **MySQL and the exposed Traefik dashboard now bind to loopback.** To retain
  remote access set `MYSQL_BIND_ADDRESS` or `TRAEFIK_DASHBOARD_BIND` to a
  trusted host interface and review firewall rules.
- **Cabot and Redash** no longer publish port 5000. Use Traefik and set a URL-safe
  `DB_PASS` for fresh installations. Review existing PostgreSQL trust rules.
- **Monica and Sentry** users must preserve their existing `APP_KEY` and
  `SENTRY_SECRET_KEY` in the private deployment file. Do this before updating.
  Never generate replacement keys for an existing database without a migration.
- **[Monica on Apache](services/monica/README.md#upgrading-from-apache)** users must copy uploads out of the old container before recreating it.
- **Before pulling a new stack**, compare the rendered images against your
  running deployment. Preserve the existing Compose file or OCI digest,
  secrets and tested backups. The CI startup tests use fresh volumes.
  Existing databases require a separate migration.

| Upgrade | Before starting the updated stack |
|---|---|
| [PostgreSQL](docs/POSTGRES_UPGRADE.md) | Pin the deployed major until a restore or `pg_upgrade` has been rehearsed. Explicit `PGDATA` preserves the mount path only. |
| [MySQL, Directus and Monica](docs/MYSQL_UPGRADE.md) | Upgrade 8.4 through 9.7 LTS before 26.10. Preserve credentials and app keys. |
| [Silo](./services/silo/README.md#upgrading-an-existing-store) | The former `minio` stack is now `silo`. Stop the old server, migrate the environment file and reconnect both volumes before starting Silo. |
| [GitLab](./services/gitlab/README.md) | Save the existing encrypted settings key before recreating the container. Stop at the latest 19.2 and 19.5 patches on the way from 19.1 to 19.7. Wait for background migrations at each stop. |
| [Sentry](./services/sentry/README.md) | Plan Kafka and data store upgrades separately. Keep the broker and topic tooling aligned. |
| [n8n](./services/n8n/README.md) | Review task runner settings and workflows before switching from 2.x to 3.x. |
| [Zabbix](./services/zabbix/README.md) | Back up the database before server schema migration. Check the MariaDB version and collation. |
| [Graylog](./services/graylog/README.md) | Keep the supported search and MongoDB versions. Plan the OpenSearch migration separately. |
| [SonarQube](./services/sonarqube/README.md) | Verify the active database before changing JDBC settings. An embedded database and PostgreSQL have separate data. |
| [Cabot](./services/cabot/README.md) and [Redash](./services/redash/README.md) | Drain queues and check worker health after replacing brokers or caches. |

## Quick Start

Use Docker Engine 25+ and Docker Compose 2.34.0+ for the following commands.
Deploy [one Traefik mode](#networking-modes) first. For an **empty** Metabase
installation, set your domain and generate a private database password in Bash.
Keep the original file and database credentials on upgrades.

```bash
(
  set +x
  set -eC
  umask 077
  password=$(openssl rand -hex 32)
  cat > .env.metabase <<EOF
SERVICE_DOMAIN=metabase.example.com
DB_PASS=$password
EOF
)
```

Edit the domain before starting. Restrict access until you create the first
admin account. Choose one deployment method and review the
[Metabase upgrade notes](services/metabase/README.md#upgrade-notes) for
existing data.

### Using bc CLI Helper (Recommended)

[Install the helper](#bc-cli-installation) and run it from the directory
containing `.env.metabase`.

```bash
bc metabase config --images
bc metabase up --wait
bc metabase ps
```

### Deploy from GHCR (Manual)

```bash
docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase up -d --wait --pull always
docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase ps
```

### Clone and Customize

To edit the definition or apply overrides, follow the
[checkout instructions](docs/DEPLOYMENT.md#method-2-clone-and-customize).

## Prerequisites

| Component | Supported baseline | Check |
|---|---|---|
| Docker Engine | 25.0+ | `docker version` |
| Docker Compose | 2.34.0+ | `docker compose version` |

The CLI uses OCI references and `up --yes`. Update the Compose plugin as well
as Docker Engine. Each service guide lists its additional requirements.

## Common Operations

### Using bc CLI (Optional)

The `bc` CLI provides simplified commands for all lifecycle operations:

| Task | bc Command | Manual Equivalent |
|------|------------|-------------------|
| Start service | `bc metabase up` | `docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase up -d --pull always` |
| Stop service | `bc metabase down` | `docker compose -f oci://... down` |
| View logs | `bc metabase logs -f` | `docker compose -f oci://... logs -f` |
| Check status | `bc metabase ps` | `docker compose -f oci://... ps` |
| Update | `bc metabase update` | `docker compose -f oci://... pull && ... up -d` |

#### bc CLI Installation

```bash
# Install
curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash

# Uninstall
curl -fsSL https://raw.githubusercontent.com/beevelop/beecompose/main/scripts/install.sh | sudo bash -s -- uninstall
```

#### Pin OCI Version

Choose a [BeeCompose release](docs/OCI_NAMING.md) containing the service you
want. The following example pins this directory to an older release for
inspection. Check the images and migration requirements before starting.

```bash
bc init v26.12.1
bc metabase config --images
bc -v latest metabase config --images
```

`bc init` preserves an existing `.beecompose` file. Edit its
`BEECOMPOSE_VERSION` to change the pin. A shell variable of the same name
takes precedence over the file. The `-v` flag overrides both.

### Manual Operations

| Task | Command |
|------|---------|
| Start service | `docker compose --env-file .env up -d` |
| Stop service | `docker compose --env-file .env down` |
| View logs | `docker compose --env-file .env logs -f` |
| Check status | `docker compose --env-file .env ps` |
| Update images | `docker compose --env-file .env pull && docker compose --env-file .env up -d` |

### Using OCI Artifacts

When deploying from GHCR, include the OCI URL in each command:

```bash
# Define convenience alias
alias dc="docker compose -f oci://ghcr.io/beevelop/metabase:latest --env-file .env.metabase"

# Now use it for all operations
dc up -d
dc logs -f
dc ps
dc down
```

## Architecture

The [dependency table](docs/DEPENDENCIES.md) lists the containers and
proxy needs for each stack. Stateful services use named volumes. The
Traefik stacks also mount the Docker socket read-only. Only grant access
to trusted administrators. Long-running containers restart unless stopped,
and initialization jobs exit after setup.

### Traefik Integration

Start the chosen proxy before any routed application. The proxy creates
`traefik_default`, which applications join as an external network.
Keep application routers on `websecure`. The entrypoint handles TLS policy.

### Networking Modes

Choose one Traefik stack. Both variants use the same project and container
names. Follow the [switching guide](services/cloudflared/README.md#switching-from-exposed-traefik)
when moving an existing installation to a tunnel.

| | [Exposed Traefik](services/traefik/) | [Traefik Tunnel](services/traefik-tunnel/) |
|---|---|---|
| Proxy host ports | 80, 443 and loopback 8080 by default | None |
| TLS | Let's Encrypt via Cloudflare DNS-01 | Cloudflare edge |
| Credentials | Scoped Cloudflare DNS token | Tunnel token for [cloudflared](services/cloudflared/) |
| Order | `bc traefik up --wait` | `bc traefik-tunnel up --wait` then `bc cloudflared up --wait` |

Prepare the private files in the linked guides before starting. A tunnel
does not close host ports published by application stacks. Check GitLab
SSH, Confluence Synchrony, Graylog ingestion and Zabbix separately.

## Project Structure

```
beecompose/
├── scripts/
│   ├── bc                        # CLI helper (install system-wide)
│   ├── install.sh                # Installer for bc CLI
│   └── ...
├── services/
│   └── <service>/
│       ├── docker-compose.yml    # Compose configuration
│       ├── README.md             # Service documentation (START HERE)
│       ├── .env.example          # Example configuration (committed)
│       └── .env.<environ>        # Your secrets (gitignored)
├── docs/
│   ├── BACKUP.md                 # Backup and restore procedures
│   ├── DEPLOYMENT.md             # Deployment guide
│   └── ...
└── .github/
    └── workflows/
        └── publish-oci.yml       # OCI artifact publishing
```

## Documentation

| Document | Description |
|----------|-------------|
| [Deployment Guide](docs/DEPLOYMENT.md) | Complete deployment walkthrough |
| [OCI naming and version pins](docs/OCI_NAMING.md) | Choose a release and check its images and volumes |
| [Backup Guide](docs/BACKUP.md) | Backup and restore procedures |
| [Testing Guide](docs/TESTING.md) | Testing procedures and validation |
| [CI/CD Pipeline](.github/CI-CD.md) | Pipeline architecture and usage |

## CI/CD

Run `./scripts/validate-all-oci.sh` for the whole catalog or
`./scripts/publish-dry-run.sh metabase` for one stack. CI also checks
documentation coverage, tests release tooling, scans images and starts
eligible stacks on disposable runners. See the [pipeline guide](.github/CI-CD.md)
for exclusions and publication rules.

## Contributing

Pull requests are welcome! Please:

1. Follow existing docker-compose patterns
2. Include `.env.example` with placeholder values
3. Use named volumes (no bind mounts for OCI compatibility)
4. Include native Docker healthcheck directives
5. Add a comprehensive README.md for your service
6. Register the stack in this table, `scripts/bc` and `.github/dependabot.yml`.
7. Run DCLint and the [validation suite](docs/TESTING.md).

## Notes

- **Placeholder Values:** Examples use `example.com`, `bee` (username), and `Swordfish` (password)
- **OCI artifacts** contain the Compose definitions used to deploy services
- **Service READMEs** contain all configuration details - always check them before deploying

## License

[MIT License](LICENSE)
