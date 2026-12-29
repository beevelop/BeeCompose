# Zabbix

> **OCI Artifact** - Deploy directly from GitHub Container Registry

Enterprise-class open source distributed monitoring solution for networks, servers, virtual machines, and cloud services.

## What is an OCI Artifact?

This is a **Docker Compose OCI artifact**, not a traditional Docker image. It contains a complete docker-compose.yml configuration that you can deploy directly using Docker 25.0+.

## Upgrading from Zabbix 7.4

The server and frontend must use matching versions. Zabbix 8.0.1 supports
[MariaDB through 13.0.x](https://www.zabbix.com/documentation/8.0/en/manual/installation/requirements).
MariaDB 13.1 prevents startup. Keep database version checks enabled.

1. Plan downtime. Stop the frontend and server, back up MariaDB and custom
   scripts, and test restoration on an isolated host. Keep previous images
   and credentials for rollback.
2. Check the existing database with
   `docker compose --env-file .env.zabbix exec database mariadb -u root -p zabbix`
   from the service directory. Run
   `SELECT @@character_set_database, @@collation_database;`.
   Empty volumes now use `utf8mb4` and `utf8mb4_bin`. The startup options do
   not convert existing tables. Follow the
   [database repair procedure](https://www.zabbix.com/documentation/8.0/en/manual/appendix/install/db_charset_coll)
   for incompatible database, table or column collations before upgrading.
3. Shut down MariaDB cleanly. Follow the
   [major upgrade procedure](https://mariadb.com/docs/server/server-management/install-and-upgrade-mariadb/upgrading/upgrading-between-major-mariadb-versions),
   start the database alone, run `mariadb-upgrade -u root -p` inside the database
   container and check the logs before starting the new server.
4. Start the server and watch its logs for schema upgrade completion.
   Verify the frontend, then check proxies and agents. Review the
   [8.0 upgrade notes](https://www.zabbix.com/documentation/8.0/en/manual/installation/upgrade_notes_800)
   for changed API access and TLS certificate verification. Update imported
   templates and media types manually as needed.

To roll back, restore the pre-upgrade backup into a clean volume with the
previous server, web and database versions.

## Quick Start

**New installations only.** Keep the existing private file and database
credentials on upgrades. In a private directory, use Bash and OpenSSL to
create `.env.zabbix`. This refuses to overwrite an existing regular file.

```bash
(
  set +x
  set -eC
  umask 077
  db_pass=$(openssl rand -hex 32)
  db_root_pass=$(openssl rand -hex 32)
  cat > .env.zabbix <<EOF
COMPOSE_PROJECT_NAME=zabbix
SERVICE_DOMAIN=zabbix.example.com
DB_PASS=$db_pass
DB_ROOT_PASS=$db_root_pass
EOF
)
```

Set `SERVICE_DOMAIN` to your hostname. Restrict access until you finish the
initial account setup. Review the separately published server port before starting. Back up the file and choose one method.

### Using bc CLI

```bash
bc zabbix up
bc zabbix ps
```

### Manual Deployment

```bash
docker compose -f oci://ghcr.io/beevelop/zabbix:latest --env-file .env.zabbix up -d --pull always
docker compose -f oci://ghcr.io/beevelop/zabbix:latest --env-file .env.zabbix ps
```

## Prerequisites

- Docker 25.0+ (required for OCI artifact support)
- Docker Compose v2.34.0+
- Traefik reverse proxy (see [traefik](../traefik/))

## Dependencies

This service includes all required backing stores:

| Dependency | Container | Purpose |
|------------|-----------|---------|
| MariaDB | zabbix-mariadb | Primary database |

See [Service Dependency Graph](../../docs/DEPENDENCIES.md) for details.

## Architecture

| Container | Image | Purpose |
|-----------|-------|---------|
| zabbix-web | zabbix/zabbix-web-nginx-mysql:8.0.1-alpine | Web frontend (Nginx + PHP) |
| zabbix-server | zabbix/zabbix-server-mysql:8.0.1-alpine | Zabbix server daemon |
| zabbix-mariadb | mariadb:13.0 | MariaDB database |

## Environment Variables

### Required

| Variable | Description | Example |
|----------|-------------|---------|
| `SERVICE_DOMAIN` | Domain for Zabbix web interface | `zabbix.example.com` |
| `DB_PASS` | MariaDB user password | Generate with `openssl rand -hex 32` |
| `DB_ROOT_PASS` | MariaDB root password | Generate with `openssl rand -hex 32` |

### Optional

| Variable | Description | Default |
|----------|-------------|---------|
| `COMPOSE_PROJECT_NAME` | Docker Compose project name | `zabbix` |
| `DB_USER` | MariaDB username | `zabbix` |
| `PHP_TZ` | PHP timezone | `Europe/Berlin` |

## Volumes

| Volume | Purpose |
|--------|---------|
| `zabbix_mariadb_data` | MariaDB database files |
| `zabbix_alertscripts` | Custom alert scripts |
| `zabbix_externalscripts` | External check scripts |

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 10051 | TCP | Zabbix server (agent connections) |

## Post-Deployment

1. **Wait for initialization** - Database import takes 1-2 minutes on first start
2. **Access web interface** at `https://zabbix.example.com`
3. **Login with default credentials**:
   - Username: `Admin`
   - Password: `zabbix`
4. **Change the default password immediately**
5. **Configure hosts and monitoring templates**

### Initial Setup Checklist

- [ ] Change default Admin password
- [ ] Configure SMTP for email alerts
- [ ] Add hosts to monitor
- [ ] Apply appropriate templates
- [ ] Set up user groups and permissions
- [ ] Configure custom dashboards

### Agent Configuration

Point Zabbix agents to the server:
```ini
Server=your-server-ip
ServerActive=your-server-ip:10051
```

## Common Operations

### Using bc CLI

```bash
bc zabbix logs -f          # View logs
bc zabbix logs -f server  # View server logs specifically
bc zabbix restart          # Restart
bc zabbix down             # Stop
bc zabbix update           # Pull and recreate
```

### Using docker compose directly

```bash
# Define alias for convenience
alias dc="docker compose -f oci://ghcr.io/beevelop/zabbix:latest --env-file .env.zabbix"

# View logs
dc logs -f

# Restart
dc restart

# Stop
dc down

# Update
dc pull && dc up -d

# View server logs specifically
dc logs -f zabbix-server
```

## Troubleshooting

### Database connection timeout on first start
The database import takes time. Wait 2-3 minutes and check:
```bash
dc logs database
dc logs server
```

### Agents cannot connect
Ensure port 10051 is accessible and firewall rules allow agent connections. Test with:
```bash
telnet your-server-ip 10051
```

### Web interface slow or unresponsive
Check PHP memory limits and database performance:
```bash
dc logs web
```

### Container not healthy
Check logs with `dc logs <container>` and ensure all required environment variables are set.

### Timezone issues
Set `PHP_TZ` to your local timezone (e.g., `America/New_York`, `Europe/London`).

## Links

- [Official Documentation](https://www.zabbix.com/documentation/current/)
- [Docker Hub - Server](https://hub.docker.com/r/zabbix/zabbix-server-mysql)
- [Docker Hub - Web](https://hub.docker.com/r/zabbix/zabbix-web-nginx-mysql)
- [GitHub](https://github.com/zabbix/zabbix)
